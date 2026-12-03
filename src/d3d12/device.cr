module D3D12
  # Layouts of buffer-backed copies of texture subresources, from
  # `Device#copyable_footprints`.
  record Footprints, layouts : Array(LibD3D12::PlacedSubresourceFootprint),
    row_counts : Array(UInt32), row_sizes : Array(UInt64), total_bytes : UInt64

  # `ID3D12Device`.
  class Device < COMObject
    # Debug-layer messages, when the device was created with it enabled.
    getter info_queue : InfoQueue?

    def self.iid : LibD3D12::GUID
      IID::Device
    end

    # Creates a device on *adapter* (the default adapter when `nil`).
    def self.create(adapter : Adapter? = nil, feature_level : FeatureLevel = FeatureLevel::Level11_0) : Device
      iid = IID::Device
      hr = LibD3D12.create_device(adapter ? adapter.to_unsafe : Pointer(Void).null, feature_level, pointerof(iid), out ptr)
      D3D12.check(hr, "D3D12CreateDevice")
      device = new(ptr)
      device.attach_info_queue
      device
    end

    protected def attach_info_queue : Nil
      @info_queue = query?(InfoQueue)
    end

    def release : Nil
      @info_queue.try &.release
      @info_queue = nil
      super
    end

    # Raises `Error` unless *hr* succeeded, adding debug-layer messages and
    # the device-removed reason when available.
    def check(hr : Int32, operation : String) : Nil
      return if hr >= 0
      details = [] of String
      if queue = @info_queue
        queue.drain.each { |message| details << message.to_s }
      end
      error = Error.new(hr, operation)
      if error.device_lost?
        reason = device_removed_reason
        details << "Device removed reason: #{Error.new(reason, "device").name} (0x#{reason.to_u32!.to_s(16)})" if reason < 0
      end
      raise Error.new(hr, operation, details.join('\n'))
    end

    # `GetDeviceRemovedReason`: 0 (S_OK) while the device is alive.
    def device_removed_reason : Int32
      vcall(VTable::Device::GetDeviceRemovedReason, Proc(Void*, Int32))
    end

    def create_command_queue(type : CommandListType = CommandListType::Direct, priority : Int32 = 0, flags : CommandQueueFlags = CommandQueueFlags::None) : CommandQueue
      desc = LibD3D12::CommandQueueDesc.new(type: type, priority: priority, flags: flags, node_mask: 0)
      iid = IID::CommandQueue
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateCommandQueue, Proc(Void*, LibD3D12::CommandQueueDesc*, LibD3D12::GUID*, Void**, Int32), pointerof(desc), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateCommandQueue")
      CommandQueue.new(ptr)
    end

    def create_command_allocator(type : CommandListType = CommandListType::Direct) : CommandAllocator
      iid = IID::CommandAllocator
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateCommandAllocator, Proc(Void*, CommandListType, LibD3D12::GUID*, Void**, Int32), type, pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateCommandAllocator")
      CommandAllocator.new(ptr)
    end

    # Creates a command list in the recording state.
    def create_command_list(allocator : CommandAllocator, type : CommandListType = CommandListType::Direct, pipeline_state : PipelineState? = nil) : GraphicsCommandList
      iid = IID::GraphicsCommandList
      pso = pipeline_state ? pipeline_state.to_unsafe : Pointer(Void).null
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateCommandList, Proc(Void*, UInt32, CommandListType, Void*, Void*, LibD3D12::GUID*, Void**, Int32),
        0_u32, type, allocator.to_unsafe, pso, pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateCommandList")
      GraphicsCommandList.new(ptr)
    end

    def create_fence(initial_value : UInt64 = 0_u64, flags : FenceFlags = FenceFlags::None) : Fence
      iid = IID::Fence
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateFence, Proc(Void*, UInt64, FenceFlags, LibD3D12::GUID*, Void**, Int32), initial_value, flags, pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateFence")
      Fence.new(ptr)
    end

    # Creates a descriptor heap. CBV/SRV/UAV and sampler heaps can be
    # *shader_visible*; RTV and DSV heaps cannot.
    def create_descriptor_heap(type : DescriptorHeapType, count : Int, shader_visible : Bool = false) : DescriptorHeap
      flags = shader_visible ? DescriptorHeapFlags::ShaderVisible : DescriptorHeapFlags::None
      desc = LibD3D12::DescriptorHeapDesc.new(type: type, num_descriptors: count.to_u32, flags: flags, node_mask: 0)
      iid = IID::DescriptorHeap
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateDescriptorHeap, Proc(Void*, LibD3D12::DescriptorHeapDesc*, LibD3D12::GUID*, Void**, Int32), pointerof(desc), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateDescriptorHeap")
      DescriptorHeap.new(ptr, descriptor_increment(type))
    end

    # Byte distance between consecutive descriptors of *type*.
    def descriptor_increment(type : DescriptorHeapType) : UInt32
      vcall(VTable::Device::GetDescriptorHandleIncrementSize, Proc(Void*, DescriptorHeapType, UInt32), type)
    end

    # Creates a root signature from serialized bytes.
    def create_root_signature(bytecode : Bytes) : RootSignature
      iid = IID::RootSignature
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateRootSignature, Proc(Void*, UInt32, Void*, LibC::SizeT, LibD3D12::GUID*, Void**, Int32),
        0_u32, bytecode.to_unsafe.as(Void*), LibC::SizeT.new(bytecode.size), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateRootSignature")
      RootSignature.new(ptr)
    end

    # Serializes *desc* (root signature version 1.0) and creates it.
    def create_root_signature(desc : RootSignatureDesc) : RootSignature
      blob = desc.serialize
      begin
        create_root_signature(blob.to_slice)
      ensure
        blob.release
      end
    end

    def create_graphics_pipeline_state(desc : GraphicsPipelineDesc) : PipelineState
      desc.with_native { |native| create_graphics_pipeline_state(native) }
    end

    # Creates a graphics pipeline from a native description. Every pointer
    # in *desc* must stay valid for the duration of the call.
    def create_graphics_pipeline_state(desc : LibD3D12::GraphicsPipelineStateDesc) : PipelineState
      iid = IID::PipelineState
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateGraphicsPipelineState, Proc(Void*, LibD3D12::GraphicsPipelineStateDesc*, LibD3D12::GUID*, Void**, Int32), pointerof(desc), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateGraphicsPipelineState")
      PipelineState.new(ptr)
    end

    def create_compute_pipeline_state(root_signature : RootSignature, compute_shader : Bytes) : PipelineState
      desc = LibD3D12::ComputePipelineStateDesc.new(
        root_signature: root_signature.to_unsafe,
        cs: LibD3D12::ShaderBytecode.new(shader_bytecode: compute_shader.to_unsafe.as(Void*), bytecode_length: compute_shader.size))
      iid = IID::PipelineState
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateComputePipelineState, Proc(Void*, LibD3D12::ComputePipelineStateDesc*, LibD3D12::GUID*, Void**, Int32), pointerof(desc), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateComputePipelineState")
      PipelineState.new(ptr)
    end

    # Creates a resource with its own implicit heap of *heap_type*.
    def create_committed_resource(heap_type : HeapType, desc : LibD3D12::ResourceDesc, initial_state : ResourceStates,
                                  clear_value : LibD3D12::ClearValue? = nil, heap_flags : HeapFlags = HeapFlags::None) : Resource
      heap = LibD3D12::HeapProperties.new(type: heap_type, cpu_page_property: CPUPageProperty::Unknown,
        memory_pool_preference: MemoryPool::Unknown, creation_node_mask: 1, visible_node_mask: 1)
      iid = IID::Resource
      clear = clear_value || LibD3D12::ClearValue.new
      clear_pointer = clear_value ? pointerof(clear) : Pointer(LibD3D12::ClearValue).null
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateCommittedResource,
        Proc(Void*, LibD3D12::HeapProperties*, HeapFlags, LibD3D12::ResourceDesc*, ResourceStates, LibD3D12::ClearValue*, LibD3D12::GUID*, Void**, Int32),
        pointerof(heap), heap_flags, pointerof(desc), initial_state, clear_pointer, pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateCommittedResource")
      Resource.new(ptr)
    end

    # Creates a buffer of *size* bytes. Upload heaps start in `GenericRead`
    # and readback heaps in `CopyDest`, as Direct3D 12 requires.
    def create_buffer(size : Int, heap_type : HeapType = HeapType::Default, initial_state : ResourceStates? = nil,
                      flags : ResourceFlags = ResourceFlags::None) : Resource
      state = initial_state || case heap_type
      when .upload?   then ResourceStates::GenericRead
      when .readback? then ResourceStates::CopyDest
      else                 ResourceStates::Common
      end
      create_committed_resource(heap_type, D3D12.buffer_desc(size, flags), state)
    end

    # Creates a 2D texture (or texture array, or cube map with 6 × n slices).
    def create_texture_2d(width : Int, height : Int, format : Format, *, array_size : Int = 1, mip_levels : Int = 1,
                          sample_count : Int = 1, flags : ResourceFlags = ResourceFlags::None,
                          initial_state : ResourceStates = ResourceStates::Common, clear_value : LibD3D12::ClearValue? = nil) : Resource
      desc = D3D12.texture_2d_desc(width, height, format, array_size: array_size, mip_levels: mip_levels, sample_count: sample_count, flags: flags)
      create_committed_resource(HeapType::Default, desc, initial_state, clear_value)
    end

    def create_render_target_view(resource : Resource?, handle : LibD3D12::CPUDescriptorHandle, desc : LibD3D12::RenderTargetViewDesc? = nil) : Nil
      native = desc || LibD3D12::RenderTargetViewDesc.new
      pointer = desc ? pointerof(native) : Pointer(LibD3D12::RenderTargetViewDesc).null
      vcall(VTable::Device::CreateRenderTargetView, Proc(Void*, Void*, LibD3D12::RenderTargetViewDesc*, LibC::SizeT, Nil),
        D3D12.unsafe(resource), pointer, handle.ptr)
    end

    def create_depth_stencil_view(resource : Resource?, handle : LibD3D12::CPUDescriptorHandle, desc : LibD3D12::DepthStencilViewDesc? = nil) : Nil
      native = desc || LibD3D12::DepthStencilViewDesc.new
      pointer = desc ? pointerof(native) : Pointer(LibD3D12::DepthStencilViewDesc).null
      vcall(VTable::Device::CreateDepthStencilView, Proc(Void*, Void*, LibD3D12::DepthStencilViewDesc*, LibC::SizeT, Nil),
        D3D12.unsafe(resource), pointer, handle.ptr)
    end

    def create_shader_resource_view(resource : Resource?, handle : LibD3D12::CPUDescriptorHandle, desc : LibD3D12::ShaderResourceViewDesc? = nil) : Nil
      native = desc || LibD3D12::ShaderResourceViewDesc.new
      pointer = desc ? pointerof(native) : Pointer(LibD3D12::ShaderResourceViewDesc).null
      vcall(VTable::Device::CreateShaderResourceView, Proc(Void*, Void*, LibD3D12::ShaderResourceViewDesc*, LibC::SizeT, Nil),
        D3D12.unsafe(resource), pointer, handle.ptr)
    end

    def create_unordered_access_view(resource : Resource?, handle : LibD3D12::CPUDescriptorHandle, desc : LibD3D12::UnorderedAccessViewDesc? = nil, counter : Resource? = nil) : Nil
      native = desc || LibD3D12::UnorderedAccessViewDesc.new
      pointer = desc ? pointerof(native) : Pointer(LibD3D12::UnorderedAccessViewDesc).null
      vcall(VTable::Device::CreateUnorderedAccessView, Proc(Void*, Void*, Void*, LibD3D12::UnorderedAccessViewDesc*, LibC::SizeT, Nil),
        D3D12.unsafe(resource), D3D12.unsafe(counter), pointer, handle.ptr)
    end

    # Creates a constant buffer view of *size* bytes (a multiple of 256) at
    # GPU virtual address *location*.
    def create_constant_buffer_view(location : UInt64, size : Int, handle : LibD3D12::CPUDescriptorHandle) : Nil
      desc = LibD3D12::ConstantBufferViewDesc.new(buffer_location: location, size_in_bytes: size.to_u32)
      vcall(VTable::Device::CreateConstantBufferView, Proc(Void*, LibD3D12::ConstantBufferViewDesc*, LibC::SizeT, Nil), pointerof(desc), handle.ptr)
    end

    def create_sampler(desc : LibD3D12::SamplerDesc, handle : LibD3D12::CPUDescriptorHandle) : Nil
      vcall(VTable::Device::CreateSampler, Proc(Void*, LibD3D12::SamplerDesc*, LibC::SizeT, Nil), pointerof(desc), handle.ptr)
    end

    # Copies *count* descriptors of *type* between CPU descriptor ranges.
    def copy_descriptors(count : Int, destination : LibD3D12::CPUDescriptorHandle, source : LibD3D12::CPUDescriptorHandle, type : DescriptorHeapType) : Nil
      vcall(VTable::Device::CopyDescriptorsSimple, Proc(Void*, UInt32, LibC::SizeT, LibC::SizeT, DescriptorHeapType, Nil),
        count.to_u32, destination.ptr, source.ptr, type)
    end

    # Layouts for copying subresources of *desc* to or from a buffer.
    def copyable_footprints(desc : LibD3D12::ResourceDesc, first_subresource : Int = 0, count : Int = 1, base_offset : UInt64 = 0_u64) : Footprints
      layouts = Array(LibD3D12::PlacedSubresourceFootprint).new(count) { LibD3D12::PlacedSubresourceFootprint.new }
      rows = Array(UInt32).new(count, 0_u32)
      sizes = Array(UInt64).new(count, 0_u64)
      total = 0_u64
      vcall(VTable::Device::GetCopyableFootprints,
        Proc(Void*, LibD3D12::ResourceDesc*, UInt32, UInt32, UInt64, LibD3D12::PlacedSubresourceFootprint*, UInt32*, UInt64*, UInt64*, Nil),
        pointerof(desc), first_subresource.to_u32, count.to_u32, base_offset, layouts.to_unsafe, rows.to_unsafe, sizes.to_unsafe, pointerof(total))
      Footprints.new(layouts, rows, sizes, total)
    end

    def create_query_heap(type : QueryHeapType, count : Int) : QueryHeap
      desc = LibD3D12::QueryHeapDesc.new(type: type, count: count.to_u32, node_mask: 0)
      iid = IID::QueryHeap
      ptr = Pointer(Void).null
      hr = vcall(VTable::Device::CreateQueryHeap, Proc(Void*, LibD3D12::QueryHeapDesc*, LibD3D12::GUID*, Void**, Int32), pointerof(desc), pointerof(iid), pointerof(ptr))
      check(hr, "ID3D12Device::CreateQueryHeap")
      QueryHeap.new(ptr)
    end

    # Format capabilities, from `CheckFeatureSupport(D3D12_FEATURE_FORMAT_SUPPORT)`.
    def format_support(format : Format) : {FormatSupport1, FormatSupport2}
      data = LibD3D12::FeatureDataFormatSupport.new(format: format)
      hr = vcall(VTable::Device::CheckFeatureSupport, Proc(Void*, Feature, Void*, UInt32, Int32),
        Feature::FormatSupport, pointerof(data).as(Void*), sizeof(LibD3D12::FeatureDataFormatSupport).to_u32)
      check(hr, "ID3D12Device::CheckFeatureSupport")
      {data.support1, data.support2}
    end

    # The number of quality levels for *sample_count* samples per pixel of
    # *format*, from `CheckFeatureSupport(D3D12_FEATURE_MULTISAMPLE_QUALITY_LEVELS)`;
    # 0 when the device cannot render *format* with that many samples.
    def multisample_quality_levels(format : Format, sample_count : Int) : UInt32
      data = LibD3D12::FeatureDataMultisampleQualityLevels.new(format: format, sample_count: sample_count.to_u32)
      hr = vcall(VTable::Device::CheckFeatureSupport, Proc(Void*, Feature, Void*, UInt32, Int32),
        Feature::MultisampleQualityLevels, pointerof(data).as(Void*), sizeof(LibD3D12::FeatureDataMultisampleQualityLevels).to_u32)
      return 0_u32 if hr < 0
      data.num_quality_levels
    end

    # Whether *format* renders with *sample_count* samples per pixel.
    def multisample?(format : Format, sample_count : Int) : Bool
      sample_count == 1 || multisample_quality_levels(format, sample_count) > 0
    end
  end

  # The interface pointer of *object*, or null.
  def self.unsafe(object : COMObject?) : Void*
    object ? object.to_unsafe : Pointer(Void).null
  end

  # A buffer resource description.
  def self.buffer_desc(size : Int, flags : ResourceFlags = ResourceFlags::None) : LibD3D12::ResourceDesc
    LibD3D12::ResourceDesc.new(dimension: ResourceDimension::Buffer, alignment: 0, width: size.to_u64, height: 1,
      depth_or_array_size: 1, mip_levels: 1, format: Format::Unknown,
      sample_desc: LibD3D12::SampleDesc.new(count: 1, quality: 0), layout: TextureLayout::RowMajor, flags: flags)
  end

  # A 2D texture resource description.
  def self.texture_2d_desc(width : Int, height : Int, format : Format, *, array_size : Int = 1, mip_levels : Int = 1,
                           sample_count : Int = 1, flags : ResourceFlags = ResourceFlags::None) : LibD3D12::ResourceDesc
    LibD3D12::ResourceDesc.new(dimension: ResourceDimension::Texture2D, alignment: 0, width: width.to_u64, height: height.to_u32,
      depth_or_array_size: array_size.to_u16, mip_levels: mip_levels.to_u16, format: format,
      sample_desc: LibD3D12::SampleDesc.new(count: sample_count.to_u32, quality: 0), layout: TextureLayout::Unknown, flags: flags)
  end

  # A clear value for render targets of *format*.
  def self.clear_color(format : Format, red : Float32, green : Float32, blue : Float32, alpha : Float32) : LibD3D12::ClearValue
    value = LibD3D12::ClearValueUnion.new
    value.color = StaticArray[red, green, blue, alpha]
    LibD3D12::ClearValue.new(format: format, value: value)
  end

  # A clear value for depth-stencil targets of *format*.
  def self.clear_depth(format : Format, depth : Float32 = 1.0_f32, stencil : UInt8 = 0_u8) : LibD3D12::ClearValue
    value = LibD3D12::ClearValueUnion.new
    value.depth_stencil = LibD3D12::DepthStencilValue.new(depth: depth, stencil: stencil)
    LibD3D12::ClearValue.new(format: format, value: value)
  end
end
