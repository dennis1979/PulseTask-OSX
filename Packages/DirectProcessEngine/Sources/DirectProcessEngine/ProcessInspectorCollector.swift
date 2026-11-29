import AppleSiliconTelemetry
import Darwin
import Foundation

/// On-demand inspector for a single PID's command arguments, open files (vnodes), and TCP/UDP sockets.
public enum ProcessInspectorCollector {
    public static func inspect(pid: pid_t) -> ProcessInspectionDetails {
        let args = readArguments(pid: pid)
        let (files, sockets) = readFileDescriptors(pid: pid)
        return ProcessInspectionDetails(
            pid: pid,
            arguments: args,
            openFiles: files,
            sockets: sockets
        )
    }

    private static func readArguments(pid: pid_t) -> [String] {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size: Int = 0
        guard sysctl(&mib, u_int(mib.count), nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else {
            return []
        }

        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, u_int(mib.count), &buffer, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else {
            return []
        }

        let argc = buffer.withUnsafeBytes { ptr -> Int32 in
            ptr.load(as: Int32.self)
        }
        guard argc > 0 && argc < 512 else { return [] }

        var idx = MemoryLayout<Int32>.size
        // Skip executable path null-terminated string
        while idx < size && buffer[idx] != 0 { idx += 1 }
        // Skip trailing NUL padding after exec path
        while idx < size && buffer[idx] == 0 { idx += 1 }

        var result: [String] = []
        result.reserveCapacity(Int(argc))

        for _ in 0..<argc {
            guard idx < size else { break }
            let start = idx
            while idx < size && buffer[idx] != 0 { idx += 1 }
            let arg = String(decoding: buffer[start..<idx], as: UTF8.self)
            result.append(arg)
            idx += 1
        }
        return result
    }

    private static func readFileDescriptors(pid: pid_t) -> ([String], [OpenSocketInfo]) {
        let bufferSize = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard bufferSize > 0 else { return ([], []) }

        let fdStride = MemoryLayout<proc_fdinfo>.stride
        let count = Int(bufferSize) / fdStride
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: count)

        let actualBytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, bufferSize)
        guard actualBytes > 0 else { return ([], []) }
        let actualCount = Int(actualBytes) / fdStride

        var files: [String] = []
        var seenFiles: Set<String> = []
        var sockets: [OpenSocketInfo] = []
        var seenSockets: Set<String> = []

        for i in 0..<actualCount {
            let fd = fds[i]
            switch Int32(fd.proc_fdtype) {
            case PROX_FDTYPE_VNODE:
                var vnodeInfo = vnode_fdinfowithpath()
                let vnodeSize = Int32(MemoryLayout<vnode_fdinfowithpath>.size)
                if proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &vnodeInfo, vnodeSize) == vnodeSize {
                    let path = withUnsafePointer(to: vnodeInfo.pvip.vip_path) { ptr in
                        ptr.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) {
                            String(cString: $0)
                        }
                    }
                    if !path.isEmpty && seenFiles.insert(path).inserted {
                        files.append(path)
                    }
                }

            case PROX_FDTYPE_SOCKET:
                var sockInfo = socket_fdinfo()
                let sockSize = Int32(MemoryLayout<socket_fdinfo>.size)
                if proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &sockInfo, sockSize) == sockSize {
                    if let parsed = parseSocket(sockInfo.psi) {
                        if seenSockets.insert(parsed.id).inserted {
                            sockets.append(parsed)
                        }
                    }
                }

            default:
                continue
            }
        }

        files.sort()
        sockets.sort { $0.protocolName < $1.protocolName }
        return (files, sockets)
    }

    private static func parseSocket(_ psi: socket_info) -> OpenSocketInfo? {
        let family = psi.soi_family
        guard family == AF_INET || family == AF_INET6 else { return nil }

        let kind = Int32(psi.soi_kind)
        if kind == SOCKINFO_TCP {
            let tcp = psi.soi_proto.pri_tcp
            let inInfo = tcp.tcpsi_ini
            let localPort = UInt16(bigEndian: UInt16(truncatingIfNeeded: inInfo.insi_lport))
            let remotePort = UInt16(bigEndian: UInt16(truncatingIfNeeded: inInfo.insi_fport))
            let localIP = formatIP(inInfo.insi_laddr, family: family)
            let remoteIP = formatIP(inInfo.insi_faddr, family: family)
            let state = tcpStateName(tcp.tcpsi_state)
            let proto = family == AF_INET6 ? "TCP6" : "TCP"
            return OpenSocketInfo(
                protocolName: proto,
                localAddress: "\(localIP):\(localPort)",
                remoteAddress: remotePort == 0 ? "*:*" : "\(remoteIP):\(remotePort)",
                state: state
            )
        } else if kind == SOCKINFO_IN {
            let inInfo = psi.soi_proto.pri_in
            let localPort = UInt16(bigEndian: UInt16(truncatingIfNeeded: inInfo.insi_lport))
            let remotePort = UInt16(bigEndian: UInt16(truncatingIfNeeded: inInfo.insi_fport))
            let localIP = formatIP(inInfo.insi_laddr, family: family)
            let remoteIP = formatIP(inInfo.insi_faddr, family: family)
            let proto = family == AF_INET6 ? "UDP6" : "UDP"
            return OpenSocketInfo(
                protocolName: proto,
                localAddress: "\(localIP):\(localPort)",
                remoteAddress: remotePort == 0 ? "*:*" : "\(remoteIP):\(remotePort)",
                state: "BOUND"
            )
        }

        return nil
    }

    private static func decodeCString(_ buf: [CChar]) -> String {
        let bytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func formatIP(_ addr: in_sockinfo.__Unnamed_union_insi_laddr, family: Int32) -> String {
        if family == AF_INET {
            var v4 = addr.ina_46.i46a_addr4
            var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            if inet_ntop(AF_INET, &v4, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                return decodeCString(buf)
            }
            return "0.0.0.0"
        } else {
            var v6 = addr.ina_6
            var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            if inet_ntop(AF_INET6, &v6, &buf, socklen_t(INET6_ADDRSTRLEN)) != nil {
                return "[\(decodeCString(buf))]"
            }
            return "[::]"
        }
    }

    private static func formatIP(_ addr: in_sockinfo.__Unnamed_union_insi_faddr, family: Int32) -> String {
        if family == AF_INET {
            var v4 = addr.ina_46.i46a_addr4
            var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            if inet_ntop(AF_INET, &v4, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                return decodeCString(buf)
            }
            return "0.0.0.0"
        } else {
            var v6 = addr.ina_6
            var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            if inet_ntop(AF_INET6, &v6, &buf, socklen_t(INET6_ADDRSTRLEN)) != nil {
                return "[\(decodeCString(buf))]"
            }
            return "[::]"
        }
    }

    private static func tcpStateName(_ state: Int32) -> String {
        switch state {
        case TSI_S_CLOSED: return "CLOSED"
        case TSI_S_LISTEN: return "LISTEN"
        case TSI_S_SYN_SENT: return "SYN_SENT"
        case TSI_S_SYN_RECEIVED: return "SYN_RECV"
        case TSI_S_ESTABLISHED: return "ESTABLISHED"
        case TSI_S__CLOSE_WAIT: return "CLOSE_WAIT"
        case TSI_S_FIN_WAIT_1: return "FIN_WAIT_1"
        case TSI_S_CLOSING: return "CLOSING"
        case TSI_S_LAST_ACK: return "LAST_ACK"
        case TSI_S_FIN_WAIT_2: return "FIN_WAIT_2"
        case TSI_S_TIME_WAIT: return "TIME_WAIT"
        default: return "STATE(\(state))"
        }
    }
}
