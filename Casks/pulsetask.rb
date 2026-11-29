cask "pulsetask" do
  arch arm: "arm64"

  version "0.2.0"
  sha256 "0767b698366fe3de4c0effdb34d00cfa2408aca93d7416c2824fc0fc71c46ae3"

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
