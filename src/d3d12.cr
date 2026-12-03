# Direct3D 12, DXGI and D3DCompile bindings with idiomatic Crystal wrappers.
#
# The declarations compile on every platform; only Windows links and runs
# them.
require "./d3d12/generated/enums"
require "./lib_d3d12"
require "./d3d12/generated/interfaces"
require "./d3d12/error"
require "./d3d12/com"
require "./d3d12/blob"
require "./d3d12/event"
require "./d3d12/debug"
require "./d3d12/resource"
require "./d3d12/descriptors"
require "./d3d12/queue"
require "./d3d12/command_list"
require "./d3d12/pipeline"
require "./d3d12/device"
require "./d3d12/dxgi"
require "./d3d12/compiler"

module D3D12
  VERSION = "0.1.0"
end
