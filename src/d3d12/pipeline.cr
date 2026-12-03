module D3D12
  alias RenderTargetBlendDesc = LibD3D12::RenderTargetBlendDesc
  alias BlendDesc = LibD3D12::BlendDesc
  alias RasterizerDesc = LibD3D12::RasterizerDesc
  alias DepthStencilDesc = LibD3D12::DepthStencilDesc
  alias DepthStencilOpDesc = LibD3D12::DepthStencilOpDesc
  alias StaticSamplerDesc = LibD3D12::StaticSamplerDesc
  alias SamplerDesc = LibD3D12::SamplerDesc

  # One range of a descriptor table.
  record DescriptorRange, type : DescriptorRangeType, count : UInt32, base_register : UInt32,
    space : UInt32 = 0_u32, offset : UInt32 = LibD3D12::D3D12_DESCRIPTOR_RANGE_OFFSET_APPEND

  # A root signature parameter: a descriptor table, inline 32-bit
  # constants, or a root CBV/SRV/UAV.
  record RootParameter, type : RootParameterType, visibility : ShaderVisibility = ShaderVisibility::All,
    ranges : Array(DescriptorRange) = [] of DescriptorRange, register : UInt32 = 0_u32, space : UInt32 = 0_u32,
    value_count : UInt32 = 0_u32 do
    def self.table(ranges : Array(DescriptorRange), visibility : ShaderVisibility = ShaderVisibility::All) : self
      new(RootParameterType::DescriptorTable, visibility, ranges)
    end

    def self.constants(value_count : Int, register : Int, space : Int = 0, visibility : ShaderVisibility = ShaderVisibility::All) : self
      new(RootParameterType::Type32BitConstants, visibility, register: register.to_u32, space: space.to_u32, value_count: value_count.to_u32)
    end

    def self.cbv(register : Int, space : Int = 0, visibility : ShaderVisibility = ShaderVisibility::All) : self
      new(RootParameterType::Cbv, visibility, register: register.to_u32, space: space.to_u32)
    end

    def self.srv(register : Int, space : Int = 0, visibility : ShaderVisibility = ShaderVisibility::All) : self
      new(RootParameterType::Srv, visibility, register: register.to_u32, space: space.to_u32)
    end

    def self.uav(register : Int, space : Int = 0, visibility : ShaderVisibility = ShaderVisibility::All) : self
      new(RootParameterType::Uav, visibility, register: register.to_u32, space: space.to_u32)
    end
  end

  # A root signature layout, serialized with `#serialize` or passed to
  # `Device#create_root_signature`.
  class RootSignatureDesc
    property parameters : Array(RootParameter)
    property static_samplers : Array(StaticSamplerDesc)
    property flags : RootSignatureFlags

    def initialize(@parameters = [] of RootParameter, @static_samplers = [] of StaticSamplerDesc,
                   @flags = RootSignatureFlags::AllowInputAssemblerInputLayout)
    end

    # Serializes to root signature version 1.0. Raises `Error` with the
    # serializer's message when the layout is invalid.
    def serialize : Blob
      ranges = parameters.map { |parameter| parameter.ranges.map { |range| native_range(range) } }
      natives = parameters.map_with_index { |parameter, index| native_parameter(parameter, ranges[index]) }
      samplers = static_samplers.dup
      desc = LibD3D12::RootSignatureDesc.new(
        num_parameters: natives.size.to_u32, parameters: natives.empty? ? Pointer(LibD3D12::RootParameter).null : natives.to_unsafe,
        num_static_samplers: samplers.size.to_u32, static_samplers: samplers.empty? ? Pointer(StaticSamplerDesc).null : samplers.to_unsafe,
        flags: flags)
      hr = LibD3D12.serialize_root_signature(pointerof(desc), RootSignatureVersion::Version1_0, out blob, out error_blob)
      if hr < 0
        message = error_blob.null? ? nil : Blob.new(error_blob).to_s
        raise Error.new(hr, "D3D12SerializeRootSignature", message)
      end
      Blob.new(error_blob).release unless error_blob.null?
      Blob.new(blob)
    end

    private def native_range(range : DescriptorRange) : LibD3D12::DescriptorRange
      LibD3D12::DescriptorRange.new(range_type: range.type, num_descriptors: range.count, base_shader_register: range.base_register,
        register_space: range.space, offset_in_descriptors_from_table_start: range.offset)
    end

    private def native_parameter(parameter : RootParameter, ranges : Array(LibD3D12::DescriptorRange)) : LibD3D12::RootParameter
      value = LibD3D12::RootParameterUnion.new
      case parameter.type
      when .descriptor_table?
        value.descriptor_table = LibD3D12::RootDescriptorTable.new(num_descriptor_ranges: ranges.size.to_u32, descriptor_ranges: ranges.to_unsafe)
      when .type32_bit_constants?
        value.constants = LibD3D12::RootConstants.new(shader_register: parameter.register, register_space: parameter.space, num_32bit_values: parameter.value_count)
      else
        value.descriptor = LibD3D12::RootDescriptor.new(shader_register: parameter.register, register_space: parameter.space)
      end
      LibD3D12::RootParameter.new(parameter_type: parameter.type, parameter: value, shader_visibility: parameter.visibility)
    end
  end

  # A static sampler description with common defaults.
  def self.static_sampler(register : Int, filter : Filter = Filter::MinMagMipLinear,
                          address : TextureAddressMode = TextureAddressMode::Clamp, *, space : Int = 0,
                          visibility : ShaderVisibility = ShaderVisibility::Pixel,
                          comparison : ComparisonFunc = ComparisonFunc::Never, max_anisotropy : Int = 1,
                          border_color : StaticBorderColor = StaticBorderColor::TransparentBlack) : StaticSamplerDesc
    StaticSamplerDesc.new(filter: filter, address_u: address, address_v: address, address_w: address, mip_lod_bias: 0,
      max_anisotropy: max_anisotropy.to_u32, comparison_func: comparison, border_color: border_color, min_lod: 0,
      max_lod: LibD3D12::D3D12_FLOAT32_MAX, shader_register: register.to_u32, register_space: space.to_u32, shader_visibility: visibility)
  end

  # A sampler description for sampler descriptor heaps.
  def self.sampler(filter : Filter = Filter::MinMagMipLinear, address : TextureAddressMode = TextureAddressMode::Clamp, *,
                   comparison : ComparisonFunc = ComparisonFunc::Never, max_anisotropy : Int = 1) : SamplerDesc
    SamplerDesc.new(filter: filter, address_u: address, address_v: address, address_w: address, mip_lod_bias: 0,
      max_anisotropy: max_anisotropy.to_u32, comparison_func: comparison, border_color: StaticArray[0_f32, 0_f32, 0_f32, 0_f32],
      min_lod: 0, max_lod: LibD3D12::D3D12_FLOAT32_MAX)
  end

  # Opaque blending with all channels written.
  def self.opaque_blend_target : RenderTargetBlendDesc
    RenderTargetBlendDesc.new(blend_enable: 0, logic_op_enable: 0, src_blend: Blend::One, dest_blend: Blend::Zero, blend_op: BlendOp::Add,
      src_blend_alpha: Blend::One, dest_blend_alpha: Blend::Zero, blend_op_alpha: BlendOp::Add, logic_op: LogicOp::Noop,
      render_target_write_mask: ColorWriteEnable::All.value.to_u8)
  end

  # Premultiplied-alpha blending (`One`, `InvSrcAlpha`).
  def self.premultiplied_blend_target : RenderTargetBlendDesc
    target = opaque_blend_target
    target.blend_enable = 1
    target.dest_blend = Blend::InvSrcAlpha
    target.dest_blend_alpha = Blend::InvSrcAlpha
    target
  end

  # A blend state using *target* for every render target.
  def self.blend_desc(target : RenderTargetBlendDesc = opaque_blend_target, alpha_to_coverage : Bool = false) : BlendDesc
    BlendDesc.new(alpha_to_coverage_enable: alpha_to_coverage ? 1 : 0, independent_blend_enable: 0,
      render_target: StaticArray(RenderTargetBlendDesc, 8).new(target))
  end

  # Rasterizer state; *fill* `Wireframe` draws edges only.
  def self.rasterizer_desc(fill : FillMode = FillMode::Solid, cull : CullMode = CullMode::None, *,
                           front_counter_clockwise : Bool = false, depth_bias : Int = 0, slope_scaled_depth_bias : Number = 0,
                           depth_clip : Bool = true, multisample : Bool = false) : RasterizerDesc
    RasterizerDesc.new(fill_mode: fill, cull_mode: cull, front_counter_clockwise: front_counter_clockwise ? 1 : 0,
      depth_bias: depth_bias.to_i32, depth_bias_clamp: 0, slope_scaled_depth_bias: slope_scaled_depth_bias.to_f32,
      depth_clip_enable: depth_clip ? 1 : 0, multisample_enable: multisample ? 1 : 0, antialiased_line_enable: 0,
      forced_sample_count: 0, conservative_raster: ConservativeRasterizationMode::Off)
  end

  # Depth-stencil state; depth testing is off unless *depth* is true.
  def self.depth_stencil_desc(depth : Bool = false, write : Bool = true, function : ComparisonFunc = ComparisonFunc::LessEqual) : DepthStencilDesc
    op = DepthStencilOpDesc.new(stencil_fail_op: StencilOp::Keep, stencil_depth_fail_op: StencilOp::Keep,
      stencil_pass_op: StencilOp::Keep, stencil_func: ComparisonFunc::Always)
    DepthStencilDesc.new(depth_enable: depth ? 1 : 0, depth_write_mask: write ? DepthWriteMask::All : DepthWriteMask::Zero,
      depth_func: function, stencil_enable: 0, stencil_read_mask: LibD3D12::D3D12_DEFAULT_STENCIL_READ_MASK,
      stencil_write_mask: LibD3D12::D3D12_DEFAULT_STENCIL_WRITE_MASK, front_face: op, back_face: op)
  end

  # One vertex attribute of an input layout.
  record InputElement, semantic : String, format : Format, offset : UInt32 = LibD3D12::D3D12_APPEND_ALIGNED_ELEMENT,
    semantic_index : UInt32 = 0_u32, slot : UInt32 = 0_u32,
    classification : InputClassification = InputClassification::PerVertexData, step_rate : UInt32 = 0_u32

  # A graphics pipeline description with Crystal-managed memory.
  class GraphicsPipelineDesc
    property root_signature : RootSignature
    property vertex_shader : Bytes
    property pixel_shader : Bytes?
    property input_layout : Array(InputElement) = [] of InputElement
    property blend : BlendDesc = D3D12.blend_desc
    property sample_mask : UInt32 = 0xffffffff_u32
    property rasterizer : RasterizerDesc = D3D12.rasterizer_desc
    property depth_stencil : DepthStencilDesc = D3D12.depth_stencil_desc
    property topology_type : PrimitiveTopologyType = PrimitiveTopologyType::Triangle
    property render_target_formats : Array(Format) = [Format::R8G8B8A8Unorm]
    property depth_stencil_format : Format = Format::Unknown
    property sample_count : Int32 = 1
    property strip_cut : IndexBufferStripCutValue = IndexBufferStripCutValue::Disabled

    def initialize(@root_signature, @vertex_shader, @pixel_shader = nil)
    end

    # Yields the native description, valid only inside the block.
    def with_native(&)
      raise ArgumentError.new("at most 8 render targets") if render_target_formats.size > 8
      names = input_layout.map(&.semantic.to_unsafe)
      elements = input_layout.map_with_index do |element, index|
        LibD3D12::InputElementDesc.new(semantic_name: names[index], semantic_index: element.semantic_index, format: element.format,
          input_slot: element.slot, aligned_byte_offset: element.offset, input_slot_class: element.classification,
          instance_data_step_rate: element.step_rate)
      end
      formats = StaticArray(Format, 8).new(Format::Unknown)
      render_target_formats.each_with_index { |format, index| formats[index] = format }
      vs = vertex_shader
      ps = pixel_shader
      desc = LibD3D12::GraphicsPipelineStateDesc.new(
        root_signature: root_signature.to_unsafe,
        vs: D3D12.bytecode(vs), ps: ps ? D3D12.bytecode(ps) : LibD3D12::ShaderBytecode.new,
        blend_state: blend, sample_mask: sample_mask, rasterizer_state: rasterizer, depth_stencil_state: depth_stencil,
        input_layout: LibD3D12::InputLayoutDesc.new(input_element_descs: elements.empty? ? Pointer(LibD3D12::InputElementDesc).null : elements.to_unsafe, num_elements: elements.size.to_u32),
        ib_strip_cut_value: strip_cut, primitive_topology_type: topology_type,
        num_render_targets: render_target_formats.size.to_u32, rtv_formats: formats, dsv_format: depth_stencil_format,
        sample_desc: LibD3D12::SampleDesc.new(count: sample_count.to_u32, quality: 0), node_mask: 0)
      result = yield desc
      # Keep the marshalled arrays reachable until the call returns.
      names.size + elements.size + vs.size + (ps.try(&.size) || 0)
      result
    end
  end

  # Shader bytecode pointing into *code*, which must outlive its use.
  def self.bytecode(code : Bytes) : LibD3D12::ShaderBytecode
    LibD3D12::ShaderBytecode.new(shader_bytecode: code.to_unsafe.as(Void*), bytecode_length: code.size)
  end
end
