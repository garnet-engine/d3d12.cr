module D3D12
  alias Viewport = LibD3D12::Viewport
  alias Rect = LibD3D12::Rect
  alias VertexBufferView = LibD3D12::VertexBufferView
  alias IndexBufferView = LibD3D12::IndexBufferView

  # `ID3D12GraphicsCommandList`.
  class GraphicsCommandList < COMObject
    def self.iid : LibD3D12::GUID
      IID::GraphicsCommandList
    end

    # Ends recording. Unlike other wrappers, `close` does not release the
    # list; call `#release` for that.
    def close : Nil
      hr = vcall(VTable::GraphicsCommandList::Close, Proc(Void*, Int32))
      D3D12.check(hr, "ID3D12GraphicsCommandList::Close")
    end

    # Starts recording again with *allocator*.
    def reset(allocator : CommandAllocator, pipeline_state : PipelineState? = nil) : Nil
      hr = vcall(VTable::GraphicsCommandList::Reset, Proc(Void*, Void*, Void*, Int32), allocator.to_unsafe, D3D12.unsafe(pipeline_state))
      D3D12.check(hr, "ID3D12GraphicsCommandList::Reset")
    end

    def resource_barriers(barriers : Array(LibD3D12::ResourceBarrier)) : Nil
      return if barriers.empty?
      vcall(VTable::GraphicsCommandList::ResourceBarrier, Proc(Void*, UInt32, LibD3D12::ResourceBarrier*, Nil), barriers.size.to_u32, barriers.to_unsafe)
    end

    def resource_barrier(barrier : LibD3D12::ResourceBarrier) : Nil
      vcall(VTable::GraphicsCommandList::ResourceBarrier, Proc(Void*, UInt32, LibD3D12::ResourceBarrier*, Nil), 1_u32, pointerof(barrier))
    end

    # Records a state transition of *resource* (all subresources by default).
    def transition(resource : Resource, before : ResourceStates, after : ResourceStates,
                   subresource : UInt32 = LibD3D12::D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES) : Nil
      resource_barrier(D3D12.transition_barrier(resource, before, after, subresource))
    end

    def clear_render_target_view(handle : CPUDescriptorHandle, color : {Float32, Float32, Float32, Float32}) : Nil
      rgba = StaticArray[color[0], color[1], color[2], color[3]]
      vcall(VTable::GraphicsCommandList::ClearRenderTargetView, Proc(Void*, LibC::SizeT, Float32*, UInt32, Rect*, Nil),
        handle.ptr, rgba.to_unsafe, 0_u32, Pointer(Rect).null)
    end

    def clear_depth_stencil_view(handle : CPUDescriptorHandle, flags : ClearFlags = ClearFlags::Depth, depth : Float32 = 1.0_f32, stencil : UInt8 = 0_u8) : Nil
      vcall(VTable::GraphicsCommandList::ClearDepthStencilView, Proc(Void*, LibC::SizeT, ClearFlags, Float32, UInt8, UInt32, Rect*, Nil),
        handle.ptr, flags, depth, stencil, 0_u32, Pointer(Rect).null)
    end

    # Binds render targets and an optional depth-stencil view.
    def set_render_targets(targets : Array(CPUDescriptorHandle), depth_stencil : CPUDescriptorHandle? = nil) : Nil
      dsv = depth_stencil || CPUDescriptorHandle.new
      dsv_pointer = depth_stencil ? pointerof(dsv) : Pointer(CPUDescriptorHandle).null
      targets_pointer = targets.empty? ? Pointer(CPUDescriptorHandle).null : targets.to_unsafe
      vcall(VTable::GraphicsCommandList::OMSetRenderTargets, Proc(Void*, UInt32, CPUDescriptorHandle*, Int32, CPUDescriptorHandle*, Nil),
        targets.size.to_u32, targets_pointer, 0, dsv_pointer)
    end

    def set_viewports(viewports : Array(Viewport)) : Nil
      vcall(VTable::GraphicsCommandList::RSSetViewports, Proc(Void*, UInt32, Viewport*, Nil), viewports.size.to_u32, viewports.to_unsafe)
    end

    def set_viewport(x : Number, y : Number, width : Number, height : Number, min_depth : Number = 0, max_depth : Number = 1) : Nil
      set_viewports([Viewport.new(top_left_x: x.to_f32, top_left_y: y.to_f32, width: width.to_f32, height: height.to_f32, min_depth: min_depth.to_f32, max_depth: max_depth.to_f32)])
    end

    def set_scissor_rects(rects : Array(Rect)) : Nil
      vcall(VTable::GraphicsCommandList::RSSetScissorRects, Proc(Void*, UInt32, Rect*, Nil), rects.size.to_u32, rects.to_unsafe)
    end

    def set_scissor_rect(left : Int, top : Int, right : Int, bottom : Int) : Nil
      set_scissor_rects([Rect.new(left: left.to_i32, top: top.to_i32, right: right.to_i32, bottom: bottom.to_i32)])
    end

    def set_primitive_topology(topology : PrimitiveTopology) : Nil
      vcall(VTable::GraphicsCommandList::IASetPrimitiveTopology, Proc(Void*, PrimitiveTopology, Nil), topology)
    end

    def set_vertex_buffers(start_slot : Int, views : Array(VertexBufferView)) : Nil
      vcall(VTable::GraphicsCommandList::IASetVertexBuffers, Proc(Void*, UInt32, UInt32, VertexBufferView*, Nil), start_slot.to_u32, views.size.to_u32, views.to_unsafe)
    end

    def set_index_buffer(view : IndexBufferView?) : Nil
      native = view || IndexBufferView.new
      pointer = view ? pointerof(native) : Pointer(IndexBufferView).null
      vcall(VTable::GraphicsCommandList::IASetIndexBuffer, Proc(Void*, IndexBufferView*, Nil), pointer)
    end

    def set_pipeline_state(pipeline_state : PipelineState) : Nil
      vcall(VTable::GraphicsCommandList::SetPipelineState, Proc(Void*, Void*, Nil), pipeline_state.to_unsafe)
    end

    def set_graphics_root_signature(root_signature : RootSignature) : Nil
      vcall(VTable::GraphicsCommandList::SetGraphicsRootSignature, Proc(Void*, Void*, Nil), root_signature.to_unsafe)
    end

    def set_compute_root_signature(root_signature : RootSignature) : Nil
      vcall(VTable::GraphicsCommandList::SetComputeRootSignature, Proc(Void*, Void*, Nil), root_signature.to_unsafe)
    end

    # Binds shader-visible heaps (at most one CBV/SRV/UAV and one sampler heap).
    def set_descriptor_heaps(heaps : Array(DescriptorHeap)) : Nil
      pointers = heaps.map(&.to_unsafe)
      vcall(VTable::GraphicsCommandList::SetDescriptorHeaps, Proc(Void*, UInt32, Void**, Nil), pointers.size.to_u32, pointers.to_unsafe)
    end

    def set_graphics_root_descriptor_table(index : Int, base : GPUDescriptorHandle) : Nil
      vcall(VTable::GraphicsCommandList::SetGraphicsRootDescriptorTable, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, base.ptr)
    end

    def set_compute_root_descriptor_table(index : Int, base : GPUDescriptorHandle) : Nil
      vcall(VTable::GraphicsCommandList::SetComputeRootDescriptorTable, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, base.ptr)
    end

    # Sets root constants from *values* (32-bit words) at *offset* words.
    def set_graphics_root_constants(index : Int, values : Slice(UInt32) | Slice(Float32) | Slice(Int32), offset : Int = 0) : Nil
      vcall(VTable::GraphicsCommandList::SetGraphicsRoot32BitConstants, Proc(Void*, UInt32, UInt32, Void*, UInt32, Nil),
        index.to_u32, values.size.to_u32, values.to_unsafe.as(Void*), offset.to_u32)
    end

    # :ditto:
    def set_compute_root_constants(index : Int, values : Slice(UInt32) | Slice(Float32) | Slice(Int32), offset : Int = 0) : Nil
      vcall(VTable::GraphicsCommandList::SetComputeRoot32BitConstants, Proc(Void*, UInt32, UInt32, Void*, UInt32, Nil),
        index.to_u32, values.size.to_u32, values.to_unsafe.as(Void*), offset.to_u32)
    end

    def set_graphics_root_constant_buffer_view(index : Int, address : UInt64) : Nil
      vcall(VTable::GraphicsCommandList::SetGraphicsRootConstantBufferView, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, address)
    end

    def set_compute_root_constant_buffer_view(index : Int, address : UInt64) : Nil
      vcall(VTable::GraphicsCommandList::SetComputeRootConstantBufferView, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, address)
    end

    def set_graphics_root_shader_resource_view(index : Int, address : UInt64) : Nil
      vcall(VTable::GraphicsCommandList::SetGraphicsRootShaderResourceView, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, address)
    end

    def set_compute_root_unordered_access_view(index : Int, address : UInt64) : Nil
      vcall(VTable::GraphicsCommandList::SetComputeRootUnorderedAccessView, Proc(Void*, UInt32, UInt64, Nil), index.to_u32, address)
    end

    def set_blend_factor(color : {Float32, Float32, Float32, Float32}) : Nil
      rgba = StaticArray[color[0], color[1], color[2], color[3]]
      vcall(VTable::GraphicsCommandList::OMSetBlendFactor, Proc(Void*, Float32*, Nil), rgba.to_unsafe)
    end

    def set_stencil_ref(value : Int) : Nil
      vcall(VTable::GraphicsCommandList::OMSetStencilRef, Proc(Void*, UInt32, Nil), value.to_u32)
    end

    def draw_instanced(vertex_count : Int, instance_count : Int = 1, start_vertex : Int = 0, start_instance : Int = 0) : Nil
      vcall(VTable::GraphicsCommandList::DrawInstanced, Proc(Void*, UInt32, UInt32, UInt32, UInt32, Nil),
        vertex_count.to_u32, instance_count.to_u32, start_vertex.to_u32, start_instance.to_u32)
    end

    def draw_indexed_instanced(index_count : Int, instance_count : Int = 1, start_index : Int = 0, base_vertex : Int = 0, start_instance : Int = 0) : Nil
      vcall(VTable::GraphicsCommandList::DrawIndexedInstanced, Proc(Void*, UInt32, UInt32, UInt32, Int32, UInt32, Nil),
        index_count.to_u32, instance_count.to_u32, start_index.to_u32, base_vertex.to_i32, start_instance.to_u32)
    end

    def dispatch(x : Int, y : Int = 1, z : Int = 1) : Nil
      vcall(VTable::GraphicsCommandList::Dispatch, Proc(Void*, UInt32, UInt32, UInt32, Nil), x.to_u32, y.to_u32, z.to_u32)
    end

    def copy_buffer_region(destination : Resource, destination_offset : Int, source : Resource, source_offset : Int, size : Int) : Nil
      vcall(VTable::GraphicsCommandList::CopyBufferRegion, Proc(Void*, Void*, UInt64, Void*, UInt64, UInt64, Nil),
        destination.to_unsafe, destination_offset.to_u64, source.to_unsafe, source_offset.to_u64, size.to_u64)
    end

    # Copies a texture region. *source_box* limits the copied region;
    # `nil` copies the whole source subresource.
    def copy_texture_region(destination : LibD3D12::TextureCopyLocation, source : LibD3D12::TextureCopyLocation,
                            x : Int = 0, y : Int = 0, z : Int = 0, source_box : LibD3D12::Box? = nil) : Nil
      box = source_box || LibD3D12::Box.new
      box_pointer = source_box ? pointerof(box) : Pointer(LibD3D12::Box).null
      vcall(VTable::GraphicsCommandList::CopyTextureRegion,
        Proc(Void*, LibD3D12::TextureCopyLocation*, UInt32, UInt32, UInt32, LibD3D12::TextureCopyLocation*, LibD3D12::Box*, Nil),
        pointerof(destination), x.to_u32, y.to_u32, z.to_u32, pointerof(source), box_pointer)
    end

    def copy_resource(destination : Resource, source : Resource) : Nil
      vcall(VTable::GraphicsCommandList::CopyResource, Proc(Void*, Void*, Void*, Nil), destination.to_unsafe, source.to_unsafe)
    end

    # Resolves a multisampled subresource into a single-sampled one.
    def resolve_subresource(destination : Resource, destination_subresource : Int, source : Resource, source_subresource : Int, format : Format) : Nil
      vcall(VTable::GraphicsCommandList::ResolveSubresource, Proc(Void*, Void*, UInt32, Void*, UInt32, Format, Nil),
        destination.to_unsafe, destination_subresource.to_u32, source.to_unsafe, source_subresource.to_u32, format)
    end

    def begin_query(heap : QueryHeap, type : QueryType, index : Int) : Nil
      vcall(VTable::GraphicsCommandList::BeginQuery, Proc(Void*, Void*, QueryType, UInt32, Nil), heap.to_unsafe, type, index.to_u32)
    end

    # Ends a query; for `QueryType::Timestamp` this writes the timestamp.
    def end_query(heap : QueryHeap, type : QueryType, index : Int) : Nil
      vcall(VTable::GraphicsCommandList::EndQuery, Proc(Void*, Void*, QueryType, UInt32, Nil), heap.to_unsafe, type, index.to_u32)
    end

    # Writes *count* query results (64-bit each) into *destination* at
    # *offset* (a multiple of 8).
    def resolve_query_data(heap : QueryHeap, type : QueryType, start : Int, count : Int, destination : Resource, offset : Int = 0) : Nil
      vcall(VTable::GraphicsCommandList::ResolveQueryData, Proc(Void*, Void*, QueryType, UInt32, UInt32, Void*, UInt64, Nil),
        heap.to_unsafe, type, start.to_u32, count.to_u32, destination.to_unsafe, offset.to_u64)
    end

    # Inserts a PIX/debugger event marker (UTF-16 text, metadata 0).
    def begin_event(name : String) : Nil
      text = name.to_utf16
      vcall(VTable::GraphicsCommandList::BeginEvent, Proc(Void*, UInt32, Void*, UInt32, Nil), 0_u32, text.to_unsafe.as(Void*), ((text.size + 1) * 2).to_u32)
    end

    def end_event : Nil
      vcall(VTable::GraphicsCommandList::EndEvent, Proc(Void*, Nil))
    end
  end
end
