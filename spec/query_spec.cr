require "./spec_helper"

{% if flag?(:win32) %}
  describe "timestamp queries" do
    it "resolves GPU timestamps into a readback buffer" do
      with_gpu do |gpu|
        gpu.queue.timestamp_frequency.should be > 0
        queries = gpu.device.create_query_heap(D3D12::QueryHeapType::Timestamp, 2)
        readback = gpu.device.create_buffer(16, D3D12::HeapType::Readback)
        format = D3D12::Format::R8G8B8A8Unorm
        target = gpu.device.create_texture_2d(64, 64, format, flags: D3D12::ResourceFlags::AllowRenderTarget,
          initial_state: D3D12::ResourceStates::RenderTarget)
        heap = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::Rtv, 1)
        gpu.device.create_render_target_view(target, heap.cpu_handle(0))
        gpu.run do |list|
          list.end_query(queries, D3D12::QueryType::Timestamp, 0)
          list.clear_render_target_view(heap.cpu_handle(0), {0.2_f32, 0.4_f32, 0.6_f32, 1.0_f32})
          list.end_query(queries, D3D12::QueryType::Timestamp, 1)
          list.resolve_query_data(queries, D3D12::QueryType::Timestamp, 0, 2, readback)
        end
        bytes = readback.read(16)
        first = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[0, 8])
        second = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[8, 8])
        first.should be > 0
        second.should be >= first
        [heap, target, readback, queries].each(&.release)
      end
    end
  end
{% end %}
