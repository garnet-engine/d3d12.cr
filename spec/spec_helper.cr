require "spec"
require "../src/d3d12"

{% if flag?(:win32) %}
  # A device with one direct queue, allocator, command list and fence.
  class GPUContext
    getter factory : D3D12::Factory
    getter adapter : D3D12::Adapter
    getter device : D3D12::Device
    getter queue : D3D12::CommandQueue
    getter allocator : D3D12::CommandAllocator
    getter list : D3D12::GraphicsCommandList
    getter fence : D3D12::Fence
    @fence_value = 0_u64

    def initialize
      D3D12.enable_debug_layer if ENV["GARNET_D3D12_DEBUG"]? == "1"
      @factory = D3D12::Factory.create
      @adapter = @factory.default_adapter
      @device = D3D12::Device.create(@adapter)
      @queue = @device.create_command_queue
      @allocator = @device.create_command_allocator
      @list = @device.create_command_list(@allocator)
      @list.close
      @fence = @device.create_fence
    end

    # Records commands in the block, submits them and waits for the GPU.
    def run(&)
      @allocator.reset
      @list.reset(@allocator)
      yield @list
      @list.close
      @queue.execute(@list)
      @fence_value += 1
      @queue.signal(@fence, @fence_value)
      @fence.wait(@fence_value, 30.seconds).should be_true
    end

    # Copies subresource 0 of *texture* into a readback buffer and returns
    # the bytes with the row pitch.
    def read_texture(texture : D3D12::Resource, state : D3D12::ResourceStates) : {Bytes, Int32}
      footprints = device.copyable_footprints(texture.desc)
      readback = device.create_buffer(footprints.total_bytes, D3D12::HeapType::Readback)
      run do |list|
        list.transition(texture, state, D3D12::ResourceStates::CopySource)
        list.copy_texture_region(D3D12.footprint_location(readback, footprints.layouts[0]), D3D12.subresource_location(texture))
        list.transition(texture, D3D12::ResourceStates::CopySource, state)
      end
      bytes = readback.read(footprints.total_bytes)
      readback.release
      {bytes, footprints.layouts[0].footprint.row_pitch.to_i32}
    end

    def release
      [@fence, @list, @allocator, @queue, @device, @adapter, @factory].each(&.release)
    end
  end

  def with_gpu(&)
    context = GPUContext.new
    begin
      yield context
    ensure
      context.release
    end
  end

  def pixel(bytes : Bytes, row_pitch : Int32, x : Int32, y : Int32) : {UInt8, UInt8, UInt8, UInt8}
    offset = y * row_pitch + x * 4
    {bytes[offset], bytes[offset + 1], bytes[offset + 2], bytes[offset + 3]}
  end
{% end %}
