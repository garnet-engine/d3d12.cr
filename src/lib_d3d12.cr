# Direct3D 12, DXGI and D3DCompiler C ABI declarations.
#
# Structures mirror the Windows SDK layouts for x86_64 (checked by
# spec/layout_spec.cr). Enumerations live in `D3D12` (generated from the
# headers by tools/generate.cr). COM interfaces are opaque pointers whose
# methods are called through their vtables by the wrappers in `D3D12`.
#
# The declarations compile on every platform so dependent shards can be
# type-checked anywhere; only Windows links the system libraries.
{% if flag?(:win32) %}
  @[Link("d3d12")]
  @[Link("dxgi")]
  @[Link("d3dcompiler")]
{% end %}
lib LibD3D12
  alias HRESULT = Int32
  alias BOOL = Int32

  struct GUID
    data1 : UInt32
    data2 : UInt16
    data3 : UInt16
    data4 : StaticArray(UInt8, 8)
  end

  struct LUID
    low_part : UInt32
    high_part : Int32
  end

  struct Rect
    left : Int32
    top : Int32
    right : Int32
    bottom : Int32
  end

  # DXGI

  struct SampleDesc
    count : UInt32
    quality : UInt32
  end

  struct AdapterDesc1
    description : StaticArray(UInt16, 128)
    vendor_id : UInt32
    device_id : UInt32
    sub_sys_id : UInt32
    revision : UInt32
    dedicated_video_memory : LibC::SizeT
    dedicated_system_memory : LibC::SizeT
    shared_system_memory : LibC::SizeT
    adapter_luid : LUID
    flags : UInt32
  end

  struct SwapChainDesc1
    width : UInt32
    height : UInt32
    format : D3D12::Format
    stereo : BOOL
    sample_desc : SampleDesc
    buffer_usage : UInt32
    buffer_count : UInt32
    scaling : D3D12::Scaling
    swap_effect : D3D12::SwapEffect
    alpha_mode : D3D12::AlphaMode
    flags : UInt32
  end

  DXGI_USAGE_SHADER_INPUT         =  0x10_u32
  DXGI_USAGE_RENDER_TARGET_OUTPUT =  0x20_u32
  DXGI_CREATE_FACTORY_DEBUG       =   0x1_u32
  DXGI_MWA_NO_ALT_ENTER           =   0x2_u32
  DXGI_PRESENT_ALLOW_TEARING      = 0x200_u32

  # Direct3D 12: queues, heaps and descriptors

  struct CommandQueueDesc
    type : D3D12::CommandListType
    priority : Int32
    flags : D3D12::CommandQueueFlags
    node_mask : UInt32
  end

  struct DescriptorHeapDesc
    type : D3D12::DescriptorHeapType
    num_descriptors : UInt32
    flags : D3D12::DescriptorHeapFlags
    node_mask : UInt32
  end

  struct CPUDescriptorHandle
    ptr : LibC::SizeT
  end

  struct GPUDescriptorHandle
    ptr : UInt64
  end

  struct QueryHeapDesc
    type : D3D12::QueryHeapType
    count : UInt32
    node_mask : UInt32
  end

  # Resources

  struct HeapProperties
    type : D3D12::HeapType
    cpu_page_property : D3D12::CPUPageProperty
    memory_pool_preference : D3D12::MemoryPool
    creation_node_mask : UInt32
    visible_node_mask : UInt32
  end

  struct ResourceDesc
    dimension : D3D12::ResourceDimension
    alignment : UInt64
    width : UInt64
    height : UInt32
    depth_or_array_size : UInt16
    mip_levels : UInt16
    format : D3D12::Format
    sample_desc : SampleDesc
    layout : D3D12::TextureLayout
    flags : D3D12::ResourceFlags
  end

  struct DepthStencilValue
    depth : Float32
    stencil : UInt8
  end

  union ClearValueUnion
    color : StaticArray(Float32, 4)
    depth_stencil : DepthStencilValue
  end

  struct ClearValue
    format : D3D12::Format
    value : ClearValueUnion
  end

  struct Range
    range_begin : LibC::SizeT
    range_end : LibC::SizeT
  end

  struct Box
    left : UInt32
    top : UInt32
    front : UInt32
    right : UInt32
    bottom : UInt32
    back : UInt32
  end

  struct SubresourceFootprint
    format : D3D12::Format
    width : UInt32
    height : UInt32
    depth : UInt32
    row_pitch : UInt32
  end

  struct PlacedSubresourceFootprint
    offset : UInt64
    footprint : SubresourceFootprint
  end

  union TextureCopyLocationUnion
    placed_footprint : PlacedSubresourceFootprint
    subresource_index : UInt32
  end

  struct TextureCopyLocation
    resource : Void*
    type : D3D12::TextureCopyType
    location : TextureCopyLocationUnion
  end

  struct ResourceTransitionBarrier
    resource : Void*
    subresource : UInt32
    state_before : D3D12::ResourceStates
    state_after : D3D12::ResourceStates
  end

  struct ResourceAliasingBarrier
    resource_before : Void*
    resource_after : Void*
  end

  struct ResourceUAVBarrier
    resource : Void*
  end

  union ResourceBarrierUnion
    transition : ResourceTransitionBarrier
    aliasing : ResourceAliasingBarrier
    uav : ResourceUAVBarrier
  end

  struct ResourceBarrier
    type : D3D12::ResourceBarrierType
    flags : D3D12::ResourceBarrierFlags
    barrier : ResourceBarrierUnion
  end

  D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES        =      0xffffffff_u32
  D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING       =          0x1688_u32
  D3D12_TEXTURE_DATA_PITCH_ALIGNMENT             =             256_u32
  D3D12_TEXTURE_DATA_PLACEMENT_ALIGNMENT         =             512_u32
  D3D12_CONSTANT_BUFFER_DATA_PLACEMENT_ALIGNMENT =             256_u32
  D3D12_SIMULTANEOUS_RENDER_TARGET_COUNT         =                   8
  D3D12_DEFAULT_STENCIL_READ_MASK                =             0xff_u8
  D3D12_DEFAULT_STENCIL_WRITE_MASK               =             0xff_u8
  D3D12_FLOAT32_MAX                              = 3.402823466e+38_f32

  # Views

  struct VertexBufferView
    buffer_location : UInt64
    size_in_bytes : UInt32
    stride_in_bytes : UInt32
  end

  struct IndexBufferView
    buffer_location : UInt64
    size_in_bytes : UInt32
    format : D3D12::Format
  end

  struct ConstantBufferViewDesc
    buffer_location : UInt64
    size_in_bytes : UInt32
  end

  struct BufferSRV
    first_element : UInt64
    num_elements : UInt32
    structure_byte_stride : UInt32
    flags : D3D12::BufferSRVFlags
  end

  struct Tex2DSRV
    most_detailed_mip : UInt32
    mip_levels : UInt32
    plane_slice : UInt32
    resource_min_lod_clamp : Float32
  end

  struct Tex2DArraySRV
    most_detailed_mip : UInt32
    mip_levels : UInt32
    first_array_slice : UInt32
    array_size : UInt32
    plane_slice : UInt32
    resource_min_lod_clamp : Float32
  end

  struct Tex3DSRV
    most_detailed_mip : UInt32
    mip_levels : UInt32
    resource_min_lod_clamp : Float32
  end

  struct TexCubeSRV
    most_detailed_mip : UInt32
    mip_levels : UInt32
    resource_min_lod_clamp : Float32
  end

  struct TexCubeArraySRV
    most_detailed_mip : UInt32
    mip_levels : UInt32
    first_2d_array_face : UInt32
    num_cubes : UInt32
    resource_min_lod_clamp : Float32
  end

  union ShaderResourceViewUnion
    buffer : BufferSRV
    texture_2d : Tex2DSRV
    texture_2d_array : Tex2DArraySRV
    texture_3d : Tex3DSRV
    texture_cube : TexCubeSRV
    texture_cube_array : TexCubeArraySRV
  end

  struct ShaderResourceViewDesc
    format : D3D12::Format
    view_dimension : D3D12::SRVDimension
    shader_4_component_mapping : UInt32
    view : ShaderResourceViewUnion
  end

  struct BufferRTV
    first_element : UInt64
    num_elements : UInt32
  end

  struct Tex2DRTV
    mip_slice : UInt32
    plane_slice : UInt32
  end

  struct Tex2DArrayRTV
    mip_slice : UInt32
    first_array_slice : UInt32
    array_size : UInt32
    plane_slice : UInt32
  end

  struct Tex3DRTV
    mip_slice : UInt32
    first_w_slice : UInt32
    w_size : UInt32
  end

  union RenderTargetViewUnion
    buffer : BufferRTV
    texture_2d : Tex2DRTV
    texture_2d_array : Tex2DArrayRTV
    texture_3d : Tex3DRTV
  end

  struct RenderTargetViewDesc
    format : D3D12::Format
    view_dimension : D3D12::RTVDimension
    view : RenderTargetViewUnion
  end

  struct Tex2DDSV
    mip_slice : UInt32
  end

  struct Tex2DArrayDSV
    mip_slice : UInt32
    first_array_slice : UInt32
    array_size : UInt32
  end

  union DepthStencilViewUnion
    texture_2d : Tex2DDSV
    texture_2d_array : Tex2DArrayDSV
  end

  struct DepthStencilViewDesc
    format : D3D12::Format
    view_dimension : D3D12::DSVDimension
    flags : D3D12::DSVFlags
    view : DepthStencilViewUnion
  end

  struct BufferUAV
    first_element : UInt64
    num_elements : UInt32
    structure_byte_stride : UInt32
    counter_offset_in_bytes : UInt64
    flags : D3D12::BufferUAVFlags
  end

  struct Tex2DUAV
    mip_slice : UInt32
    plane_slice : UInt32
  end

  struct Tex2DArrayUAV
    mip_slice : UInt32
    first_array_slice : UInt32
    array_size : UInt32
    plane_slice : UInt32
  end

  union UnorderedAccessViewUnion
    buffer : BufferUAV
    texture_2d : Tex2DUAV
    texture_2d_array : Tex2DArrayUAV
  end

  struct UnorderedAccessViewDesc
    format : D3D12::Format
    view_dimension : D3D12::UAVDimension
    view : UnorderedAccessViewUnion
  end

  struct SamplerDesc
    filter : D3D12::Filter
    address_u : D3D12::TextureAddressMode
    address_v : D3D12::TextureAddressMode
    address_w : D3D12::TextureAddressMode
    mip_lod_bias : Float32
    max_anisotropy : UInt32
    comparison_func : D3D12::ComparisonFunc
    border_color : StaticArray(Float32, 4)
    min_lod : Float32
    max_lod : Float32
  end

  # Root signatures

  struct DescriptorRange
    range_type : D3D12::DescriptorRangeType
    num_descriptors : UInt32
    base_shader_register : UInt32
    register_space : UInt32
    offset_in_descriptors_from_table_start : UInt32
  end

  D3D12_DESCRIPTOR_RANGE_OFFSET_APPEND = 0xffffffff_u32

  struct RootDescriptorTable
    num_descriptor_ranges : UInt32
    descriptor_ranges : DescriptorRange*
  end

  struct RootConstants
    shader_register : UInt32
    register_space : UInt32
    num_32bit_values : UInt32
  end

  struct RootDescriptor
    shader_register : UInt32
    register_space : UInt32
  end

  union RootParameterUnion
    descriptor_table : RootDescriptorTable
    constants : RootConstants
    descriptor : RootDescriptor
  end

  struct RootParameter
    parameter_type : D3D12::RootParameterType
    parameter : RootParameterUnion
    shader_visibility : D3D12::ShaderVisibility
  end

  struct StaticSamplerDesc
    filter : D3D12::Filter
    address_u : D3D12::TextureAddressMode
    address_v : D3D12::TextureAddressMode
    address_w : D3D12::TextureAddressMode
    mip_lod_bias : Float32
    max_anisotropy : UInt32
    comparison_func : D3D12::ComparisonFunc
    border_color : D3D12::StaticBorderColor
    min_lod : Float32
    max_lod : Float32
    shader_register : UInt32
    register_space : UInt32
    shader_visibility : D3D12::ShaderVisibility
  end

  struct RootSignatureDesc
    num_parameters : UInt32
    parameters : RootParameter*
    num_static_samplers : UInt32
    static_samplers : StaticSamplerDesc*
    flags : D3D12::RootSignatureFlags
  end

  # Pipeline state

  struct ShaderBytecode
    shader_bytecode : Void*
    bytecode_length : LibC::SizeT
  end

  struct SODeclarationEntry
    stream : UInt32
    semantic_name : UInt8*
    semantic_index : UInt32
    start_component : UInt8
    component_count : UInt8
    output_slot : UInt8
  end

  struct StreamOutputDesc
    so_declaration : SODeclarationEntry*
    num_entries : UInt32
    buffer_strides : UInt32*
    num_strides : UInt32
    rasterized_stream : UInt32
  end

  struct RenderTargetBlendDesc
    blend_enable : BOOL
    logic_op_enable : BOOL
    src_blend : D3D12::Blend
    dest_blend : D3D12::Blend
    blend_op : D3D12::BlendOp
    src_blend_alpha : D3D12::Blend
    dest_blend_alpha : D3D12::Blend
    blend_op_alpha : D3D12::BlendOp
    logic_op : D3D12::LogicOp
    render_target_write_mask : UInt8
  end

  struct BlendDesc
    alpha_to_coverage_enable : BOOL
    independent_blend_enable : BOOL
    render_target : StaticArray(RenderTargetBlendDesc, 8)
  end

  struct RasterizerDesc
    fill_mode : D3D12::FillMode
    cull_mode : D3D12::CullMode
    front_counter_clockwise : BOOL
    depth_bias : Int32
    depth_bias_clamp : Float32
    slope_scaled_depth_bias : Float32
    depth_clip_enable : BOOL
    multisample_enable : BOOL
    antialiased_line_enable : BOOL
    forced_sample_count : UInt32
    conservative_raster : D3D12::ConservativeRasterizationMode
  end

  struct DepthStencilOpDesc
    stencil_fail_op : D3D12::StencilOp
    stencil_depth_fail_op : D3D12::StencilOp
    stencil_pass_op : D3D12::StencilOp
    stencil_func : D3D12::ComparisonFunc
  end

  struct DepthStencilDesc
    depth_enable : BOOL
    depth_write_mask : D3D12::DepthWriteMask
    depth_func : D3D12::ComparisonFunc
    stencil_enable : BOOL
    stencil_read_mask : UInt8
    stencil_write_mask : UInt8
    front_face : DepthStencilOpDesc
    back_face : DepthStencilOpDesc
  end

  struct InputElementDesc
    semantic_name : UInt8*
    semantic_index : UInt32
    format : D3D12::Format
    input_slot : UInt32
    aligned_byte_offset : UInt32
    input_slot_class : D3D12::InputClassification
    instance_data_step_rate : UInt32
  end

  D3D12_APPEND_ALIGNED_ELEMENT = 0xffffffff_u32

  struct InputLayoutDesc
    input_element_descs : InputElementDesc*
    num_elements : UInt32
  end

  struct CachedPipelineState
    cached_blob : Void*
    cached_blob_size_in_bytes : LibC::SizeT
  end

  struct GraphicsPipelineStateDesc
    root_signature : Void*
    vs : ShaderBytecode
    ps : ShaderBytecode
    ds : ShaderBytecode
    hs : ShaderBytecode
    gs : ShaderBytecode
    stream_output : StreamOutputDesc
    blend_state : BlendDesc
    sample_mask : UInt32
    rasterizer_state : RasterizerDesc
    depth_stencil_state : DepthStencilDesc
    input_layout : InputLayoutDesc
    ib_strip_cut_value : D3D12::IndexBufferStripCutValue
    primitive_topology_type : D3D12::PrimitiveTopologyType
    num_render_targets : UInt32
    rtv_formats : StaticArray(D3D12::Format, 8)
    dsv_format : D3D12::Format
    sample_desc : SampleDesc
    node_mask : UInt32
    cached_pso : CachedPipelineState
    flags : D3D12::PipelineStateFlags
  end

  struct ComputePipelineStateDesc
    root_signature : Void*
    cs : ShaderBytecode
    node_mask : UInt32
    cached_pso : CachedPipelineState
    flags : D3D12::PipelineStateFlags
  end

  # Rasterizer state set on command lists

  struct Viewport
    top_left_x : Float32
    top_left_y : Float32
    width : Float32
    height : Float32
    min_depth : Float32
    max_depth : Float32
  end

  # Feature data

  struct FeatureDataFormatSupport
    format : D3D12::Format
    support1 : D3D12::FormatSupport1
    support2 : D3D12::FormatSupport2
  end

  # `D3D12_FEATURE_DATA_MULTISAMPLE_QUALITY_LEVELS`.
  struct FeatureDataMultisampleQualityLevels
    format : D3D12::Format
    sample_count : UInt32
    flags : Int32
    num_quality_levels : UInt32
  end

  # Debug layer

  struct Message
    category : D3D12::MessageCategory
    severity : D3D12::MessageSeverity
    id : Int32
    description : UInt8*
    description_byte_length : LibC::SizeT
  end

  # D3DCompiler

  struct ShaderMacro
    name : UInt8*
    definition : UInt8*
  end

  D3DCOMPILE_DEBUG                    =      0x1_u32
  D3DCOMPILE_SKIP_OPTIMIZATION        =      0x4_u32
  D3DCOMPILE_PACK_MATRIX_ROW_MAJOR    =      0x8_u32
  D3DCOMPILE_PACK_MATRIX_COLUMN_MAJOR =     0x10_u32
  D3DCOMPILE_ENABLE_STRICTNESS        =    0x800_u32
  D3DCOMPILE_OPTIMIZATION_LEVEL3      =   0x8000_u32
  D3DCOMPILE_WARNINGS_ARE_ERRORS      =  0x40000_u32
  D3DCOMPILE_ALL_RESOURCES_BOUND      = 0x200000_u32

  # Exported functions (d3d12.dll, dxgi.dll, d3dcompiler_47.dll)

  fun create_device = D3D12CreateDevice(adapter : Void*, minimum_feature_level : D3D12::FeatureLevel, riid : GUID*, device : Void**) : HRESULT
  fun get_debug_interface = D3D12GetDebugInterface(riid : GUID*, debug : Void**) : HRESULT
  fun serialize_root_signature = D3D12SerializeRootSignature(root_signature : RootSignatureDesc*, version : D3D12::RootSignatureVersion, blob : Void**, error_blob : Void**) : HRESULT
  fun create_dxgi_factory2 = CreateDXGIFactory2(flags : UInt32, riid : GUID*, factory : Void**) : HRESULT
  fun d3d_compile = D3DCompile(src_data : Void*, src_data_size : LibC::SizeT, source_name : UInt8*, defines : ShaderMacro*, include : Void*, entrypoint : UInt8*, target : UInt8*, flags1 : UInt32, flags2 : UInt32, code : Void**, error_msgs : Void**) : HRESULT
end

# Win32 event and error-message functions used by fences and errors.
lib LibD3D12Kernel
  INFINITE                      = 0xffffffff_u32
  WAIT_OBJECT_0                 =        0x0_u32
  WAIT_TIMEOUT                  =      0x102_u32
  FORMAT_MESSAGE_FROM_SYSTEM    =     0x1000_u32
  FORMAT_MESSAGE_IGNORE_INSERTS =      0x200_u32

  fun create_event_w = CreateEventW(attributes : Void*, manual_reset : Int32, initial_state : Int32, name : UInt16*) : Void*
  fun wait_for_single_object = WaitForSingleObject(handle : Void*, milliseconds : UInt32) : UInt32
  fun close_handle = CloseHandle(handle : Void*) : Int32
  fun format_message_w = FormatMessageW(flags : UInt32, source : Void*, message_id : UInt32, language_id : UInt32, buffer : UInt16*, size : UInt32, arguments : Void*) : UInt32
end
