cask "pulsetask" do
  arch arm: "arm64"

  version "0.3.1"
  sha256 "0d7de4d56ecaf5b5d57d0f7f2b677645d9a5307ce28bad86611d3937299fde38"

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
