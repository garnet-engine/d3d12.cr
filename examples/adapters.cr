# Lists DXGI adapters and creates a Direct3D 12 device on the default one
# (WARP when GARNET_D3D12_WARP=1 or no hardware adapter supports D3D12).
require "../src/d3d12"

factory = D3D12::Factory.create
factory.adapters.each do |adapter|
  desc = adapter.desc
  kind = desc.software? ? "software" : "hardware"
  puts "#{desc.name} (#{kind}, vendor 0x#{desc.vendor_id.to_s(16)}, #{desc.dedicated_video_memory // (1024 * 1024)} MiB, D3D12: #{adapter.supports_d3d12?})"
  adapter.release
end
adapter = factory.default_adapter
device = D3D12::Device.create(adapter)
queue = device.create_command_queue
puts "Device on #{adapter.desc.name}; timestamp frequency #{queue.timestamp_frequency} Hz; tearing #{factory.tearing_supported? ? "supported" : "unsupported"}"
[queue, device, adapter, factory].each(&.release)
