cask "pulsetask" do
  arch arm: "arm64"

  version "0.3.2"
  sha256 "1329c5925a69394676a51876c809c97c93a0ef3fec6b92a950eef8cb0c19ef7c"

  url "https://github.com/dennis1979/PulseTask-OSX/releases/download/v#{version}/PulseTask-#{version}-#{arch}.dmg"
  name "PulseTask"
  desc "Native Windows-style Task Manager and performance monitor for Apple Silicon Macs"
  homepage "https://github.com/dennis1979/PulseTask-OSX"

  depends_on arch: :arm64
  depends_on macos: ">= :sequoia"

  app "PulseTask.app"

  zap trash: [
    "~/Library/Preferences/com.pulsetask.mac.plist",
    "~/Library/Containers/com.pulsetask.mac.widgets",
  ]
end
