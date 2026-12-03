# Generates src/d3d12/generated/*.cr from the Direct3D 12, DXGI and
# d3dcommon C headers (mingw-w64 or Windows SDK).
#
#   crystal run tools/generate.cr -- <include-dir>
#
# The include directory defaults to Homebrew's mingw-w64 x86_64 headers.
# Only names and values are taken from the headers: enum members, vtable
# method order (the COM ABI) and interface IDs.

INCLUDE = ARGV[0]? || Dir.glob("/opt/homebrew/Cellar/mingw-w64/*/toolchain-x86_64/x86_64-w64-mingw32/include").sort.last? || abort("usage: generate.cr <include-dir>")
HEADERS = %w[d3dcommon.h dxgiformat.h dxgitype.h dxgi.h dxgi1_2.h dxgi1_3.h dxgi1_4.h dxgi1_5.h dxgi1_6.h d3d12.h d3d12sdklayers.h]
OUT     = File.join(__DIR__, "../src/d3d12/generated")

# C enum name => {Crystal name, member prefix}
ENUMS = {
  "DXGI_FORMAT"                           => {"Format", "DXGI_FORMAT_"},
  "DXGI_SWAP_EFFECT"                      => {"SwapEffect", "DXGI_SWAP_EFFECT_"},
  "DXGI_SCALING"                          => {"Scaling", "DXGI_SCALING_"},
  "DXGI_ALPHA_MODE"                       => {"AlphaMode", "DXGI_ALPHA_MODE_"},
  "DXGI_SWAP_CHAIN_FLAG"                  => {"SwapChainFlags", "DXGI_SWAP_CHAIN_FLAG_"},
  "DXGI_ADAPTER_FLAG"                     => {"AdapterFlags", "DXGI_ADAPTER_FLAG_"},
  "DXGI_FEATURE"                          => {"DXGIFeature", "DXGI_FEATURE_"},
  "DXGI_GPU_PREFERENCE"                   => {"GPUPreference", "DXGI_GPU_PREFERENCE_"},
  "D3D_FEATURE_LEVEL"                     => {"FeatureLevel", "D3D_FEATURE_LEVEL_"},
  "D3D_PRIMITIVE_TOPOLOGY"                => {"PrimitiveTopology", "D3D_PRIMITIVE_TOPOLOGY_"},
  "D3D_ROOT_SIGNATURE_VERSION"            => {"RootSignatureVersion", "D3D_ROOT_SIGNATURE_VERSION_"},
  "D3D12_COMMAND_LIST_TYPE"               => {"CommandListType", "D3D12_COMMAND_LIST_TYPE_"},
  "D3D12_COMMAND_QUEUE_FLAGS"             => {"CommandQueueFlags", "D3D12_COMMAND_QUEUE_FLAG_"},
  "D3D12_COMMAND_QUEUE_PRIORITY"          => {"CommandQueuePriority", "D3D12_COMMAND_QUEUE_PRIORITY_"},
  "D3D12_DESCRIPTOR_HEAP_TYPE"            => {"DescriptorHeapType", "D3D12_DESCRIPTOR_HEAP_TYPE_"},
  "D3D12_DESCRIPTOR_HEAP_FLAGS"           => {"DescriptorHeapFlags", "D3D12_DESCRIPTOR_HEAP_FLAG_"},
  "D3D12_HEAP_TYPE"                       => {"HeapType", "D3D12_HEAP_TYPE_"},
  "D3D12_HEAP_FLAGS"                      => {"HeapFlags", "D3D12_HEAP_FLAG_"},
  "D3D12_CPU_PAGE_PROPERTY"               => {"CPUPageProperty", "D3D12_CPU_PAGE_PROPERTY_"},
  "D3D12_MEMORY_POOL"                     => {"MemoryPool", "D3D12_MEMORY_POOL_"},
  "D3D12_RESOURCE_DIMENSION"              => {"ResourceDimension", "D3D12_RESOURCE_DIMENSION_"},
  "D3D12_TEXTURE_LAYOUT"                  => {"TextureLayout", "D3D12_TEXTURE_LAYOUT_"},
  "D3D12_RESOURCE_FLAGS"                  => {"ResourceFlags", "D3D12_RESOURCE_FLAG_"},
  "D3D12_RESOURCE_STATES"                 => {"ResourceStates", "D3D12_RESOURCE_STATE_"},
  "D3D12_RESOURCE_BARRIER_TYPE"           => {"ResourceBarrierType", "D3D12_RESOURCE_BARRIER_TYPE_"},
  "D3D12_RESOURCE_BARRIER_FLAGS"          => {"ResourceBarrierFlags", "D3D12_RESOURCE_BARRIER_FLAG_"},
  "D3D12_TEXTURE_COPY_TYPE"               => {"TextureCopyType", "D3D12_TEXTURE_COPY_TYPE_"},
  "D3D12_PRIMITIVE_TOPOLOGY_TYPE"         => {"PrimitiveTopologyType", "D3D12_PRIMITIVE_TOPOLOGY_TYPE_"},
  "D3D12_INPUT_CLASSIFICATION"            => {"InputClassification", "D3D12_INPUT_CLASSIFICATION_"},
  "D3D12_BLEND"                           => {"Blend", "D3D12_BLEND_"},
  "D3D12_BLEND_OP"                        => {"BlendOp", "D3D12_BLEND_OP_"},
  "D3D12_LOGIC_OP"                        => {"LogicOp", "D3D12_LOGIC_OP_"},
  "D3D12_COLOR_WRITE_ENABLE"              => {"ColorWriteEnable", "D3D12_COLOR_WRITE_ENABLE_"},
  "D3D12_FILL_MODE"                       => {"FillMode", "D3D12_FILL_MODE_"},
  "D3D12_CULL_MODE"                       => {"CullMode", "D3D12_CULL_MODE_"},
  "D3D12_CONSERVATIVE_RASTERIZATION_MODE" => {"ConservativeRasterizationMode", "D3D12_CONSERVATIVE_RASTERIZATION_MODE_"},
  "D3D12_DEPTH_WRITE_MASK"                => {"DepthWriteMask", "D3D12_DEPTH_WRITE_MASK_"},
  "D3D12_COMPARISON_FUNC"                 => {"ComparisonFunc", "D3D12_COMPARISON_FUNC_"},
  "D3D12_STENCIL_OP"                      => {"StencilOp", "D3D12_STENCIL_OP_"},
  "D3D12_INDEX_BUFFER_STRIP_CUT_VALUE"    => {"IndexBufferStripCutValue", "D3D12_INDEX_BUFFER_STRIP_CUT_VALUE_"},
  "D3D12_PIPELINE_STATE_FLAGS"            => {"PipelineStateFlags", "D3D12_PIPELINE_STATE_FLAG_"},
  "D3D12_ROOT_SIGNATURE_FLAGS"            => {"RootSignatureFlags", "D3D12_ROOT_SIGNATURE_FLAG_"},
  "D3D12_ROOT_PARAMETER_TYPE"             => {"RootParameterType", "D3D12_ROOT_PARAMETER_TYPE_"},
  "D3D12_SHADER_VISIBILITY"               => {"ShaderVisibility", "D3D12_SHADER_VISIBILITY_"},
  "D3D12_DESCRIPTOR_RANGE_TYPE"           => {"DescriptorRangeType", "D3D12_DESCRIPTOR_RANGE_TYPE_"},
  "D3D12_FILTER"                          => {"Filter", "D3D12_FILTER_"},
  "D3D12_TEXTURE_ADDRESS_MODE"            => {"TextureAddressMode", "D3D12_TEXTURE_ADDRESS_MODE_"},
  "D3D12_STATIC_BORDER_COLOR"             => {"StaticBorderColor", "D3D12_STATIC_BORDER_COLOR_"},
  "D3D12_SRV_DIMENSION"                   => {"SRVDimension", "D3D12_SRV_DIMENSION_"},
  "D3D12_RTV_DIMENSION"                   => {"RTVDimension", "D3D12_RTV_DIMENSION_"},
  "D3D12_DSV_DIMENSION"                   => {"DSVDimension", "D3D12_DSV_DIMENSION_"},
  "D3D12_UAV_DIMENSION"                   => {"UAVDimension", "D3D12_UAV_DIMENSION_"},
  "D3D12_DSV_FLAGS"                       => {"DSVFlags", "D3D12_DSV_FLAG_"},
  "D3D12_BUFFER_SRV_FLAGS"                => {"BufferSRVFlags", "D3D12_BUFFER_SRV_FLAG_"},
  "D3D12_BUFFER_UAV_FLAGS"                => {"BufferUAVFlags", "D3D12_BUFFER_UAV_FLAG_"},
  "D3D12_QUERY_HEAP_TYPE"                 => {"QueryHeapType", "D3D12_QUERY_HEAP_TYPE_"},
  "D3D12_QUERY_TYPE"                      => {"QueryType", "D3D12_QUERY_TYPE_"},
  "D3D12_CLEAR_FLAGS"                     => {"ClearFlags", "D3D12_CLEAR_FLAG_"},
  "D3D12_FENCE_FLAGS"                     => {"FenceFlags", "D3D12_FENCE_FLAG_"},
  "D3D12_FEATURE"                         => {"Feature", "D3D12_FEATURE_"},
  "D3D12_FORMAT_SUPPORT1"                 => {"FormatSupport1", "D3D12_FORMAT_SUPPORT1_"},
  "D3D12_FORMAT_SUPPORT2"                 => {"FormatSupport2", "D3D12_FORMAT_SUPPORT2_"},
  "D3D12_MESSAGE_SEVERITY"                => {"MessageSeverity", "D3D12_MESSAGE_SEVERITY_"},
  "D3D12_MESSAGE_CATEGORY"                => {"MessageCategory", "D3D12_MESSAGE_CATEGORY_"},
  "D3D12_SHADER_COMPONENT_MAPPING"        => {"ShaderComponentMapping", "D3D12_SHADER_COMPONENT_MAPPING_"},
  "D3D12_DESCRIPTOR_RANGE_FLAGS"          => {"DescriptorRangeFlags", "D3D12_DESCRIPTOR_RANGE_FLAG_"},
  "D3D12_ROOT_DESCRIPTOR_FLAGS"           => {"RootDescriptorFlags", "D3D12_ROOT_DESCRIPTOR_FLAG_"},
}

# Header interface name => Crystal vtable enum name
INTERFACES = {
  "ID3D10Blob"                => "Blob",
  "IDXGIAdapter1"             => "Adapter1",
  "IDXGIFactory4"             => "Factory4",
  "IDXGIFactory5"             => "Factory5",
  "IDXGISwapChain1"           => "SwapChain1",
  "IDXGISwapChain3"           => "SwapChain3",
  "ID3D12Debug"               => "Debug",
  "ID3D12InfoQueue"           => "InfoQueue",
  "ID3D12Device"              => "Device",
  "ID3D12CommandQueue"        => "CommandQueue",
  "ID3D12CommandAllocator"    => "CommandAllocator",
  "ID3D12GraphicsCommandList" => "GraphicsCommandList",
  "ID3D12Fence"               => "Fence",
  "ID3D12DescriptorHeap"      => "DescriptorHeap",
  "ID3D12RootSignature"       => "RootSignature",
  "ID3D12PipelineState"       => "PipelineState",
  "ID3D12Resource"            => "Resource",
  "ID3D12QueryHeap"           => "QueryHeap",
}

source = HEADERS.join('\n') { |header| File.read(File.join(INCLUDE, header)) }

# Evaluates the C integer expressions used in enum initialisers.
class Expr
  def initialize(@text : String, @names : Hash(String, Int64))
    @pos = 0
  end

  def parse : Int64
    value = parse_or
    raise "trailing input in #{@text.inspect}" unless rest.empty?
    value
  end

  private def rest
    @text[@pos..].lstrip
  end

  private def skip
    while @pos < @text.size && @text[@pos].whitespace?
      @pos += 1
    end
  end

  private def accept(token : String) : Bool
    skip
    return false unless @text[@pos..].starts_with?(token)
    @pos += token.size
    true
  end

  private def parse_or : Int64
    value = parse_shift
    while accept("|")
      value |= parse_shift
    end
    value
  end

  private def parse_shift : Int64
    value = parse_sum
    loop do
      if accept("<<")
        value <<= parse_sum
      elsif accept(">>")
        value >>= parse_sum
      else
        return value
      end
    end
  end

  private def parse_sum : Int64
    value = parse_unary
    loop do
      if accept("+")
        value += parse_unary
      elsif accept("-")
        value -= parse_unary
      else
        return value
      end
    end
  end

  private def parse_unary : Int64
    return -parse_unary if accept("-")
    return (~parse_unary) & 0xffffffff_i64 if accept("~")
    if accept("(")
      value = parse_or
      raise "expected ) in #{@text.inspect}" unless accept(")")
      return value
    end
    skip
    if match = @text[@pos..].match(/\A(0[xX][0-9a-fA-F]+|\d+)[uUlL]*/)
      @pos += match[0].size
      return match[1].starts_with?("0x") || match[1].starts_with?("0X") ? match[1][2..].to_i64(16) : match[1].to_i64
    end
    if match = @text[@pos..].match(/\A[A-Za-z_]\w*/)
      @pos += match[0].size
      return @names[match[0]]? || raise "unknown name #{match[0]} in #{@text.inspect}"
    end
    raise "cannot parse #{@text.inspect}"
  end
end

SPECIAL_RUNS = {"DARRAY" => "DArray", "DMS" => "DMS", "DMSARRAY" => "DMSArray", "D" => "D"}

def camel(token : String) : String
  return token.capitalize unless token.each_char.any?(&.ascii_number?)
  token.scan(/[A-Z]+|\d+/).join do |match|
    run = match[0]
    if run[0].ascii_number? || run.size == 1
      run
    else
      SPECIAL_RUNS[run]? || run.capitalize
    end
  end
end

def member_name(name : String, prefix : String) : String
  rest = name.lchop(prefix)
  if rest[0].ascii_number?
    # LEVEL_11_0, VERSION_1_0: keep the last prefix word.
    rest = "#{prefix.rchop('_').split('_').last}_#{rest}"
  end
  parts = rest.split('_').reject(&.empty?)
  String.build do |io|
    parts.each_with_index do |part, index|
      io << '_' if index > 0 && parts[index - 1][-1].ascii_number? && part[0].ascii_number?
      io << camel(part)
    end
  end
end

flag_enums = source.scan(/DEFINE_ENUM_FLAG_OPERATORS\((\w+)\)/).map(&.[1]).to_set
flag_enums.concat(%w[DXGI_SWAP_CHAIN_FLAG DXGI_ADAPTER_FLAG D3D12_COLOR_WRITE_ENABLE])

enums = String.build do |io|
  io << "# Generated by tools/generate.cr from the Direct3D 12 and DXGI headers. Do not edit.\n"
  io << "module D3D12\n"
  ENUMS.each do |c_name, (name, prefix)|
    body = source.match(/typedef enum #{c_name} \{(.*?)\} #{c_name};/m) || raise "missing enum #{c_name}"
    names = {} of String => Int64
    members = [] of {String, Int64}
    previous = -1_i64
    body[1].split(',').each do |entry|
      entry = entry.gsub(%r{/\*.*?\*/}m, "").strip
      next if entry.empty?
      key, _, expr = entry.partition('=')
      key = key.strip
      value = expr.empty? ? previous + 1 : Expr.new(expr.strip, names).parse
      names[key] = value
      previous = value
      next unless key.starts_with?(prefix)
      next if key.ends_with?("_FORCE_UINT") || key.ends_with?("_FORCE_DWORD")
      members << {member_name(key, prefix), value}
    end
    flags = flag_enums.includes?(c_name)
    base = members.any? { |(_, value)| value > Int32::MAX } ? "UInt32" : "Int32"
    io << "\n  # `" << c_name << "`\n"
    io << "  @[Flags]\n" if flags
    io << "  enum " << name << " : " << base << '\n'
    seen = Set(String).new
    members.each do |(member, value)|
      next unless seen.add?(member)
      # Crystal generates None and All for flags enums.
      next if flags && member.in?("None", "All")
      io << "    " << member << " = " << (value >= 0 && value < 10 ? value.to_s : "0x#{value.to_s(16)}") << '\n'
    end
    io << "  end\n"
  end
  io << "end\n"
end

guid = /__CRT_UUID_DECL\((\w+),\s*(0x\w+),\s*(0x\w+),\s*(0x\w+),\s*((?:0x\w+,?\s*){8})\)/
guids = source.scan(guid).to_h { |match| {match[1], match} }

interfaces = String.build do |io|
  io << "# Generated by tools/generate.cr from the Direct3D 12 and DXGI headers. Do not edit.\n"
  io << "module D3D12\n"
  io << "  # COM vtable slots in ABI order, inherited methods included.\n"
  io << "  module VTable\n"
  INTERFACES.each do |c_name, name|
    body = source.match(/typedef struct #{c_name}Vtbl \{(.*?)\} #{c_name}Vtbl;/m) || raise "missing vtable #{c_name}"
    methods = body[1].scan(/\(STDMETHODCALLTYPE \*(\w+)\)/).map(&.[1])
    raise "duplicate vtable method in #{c_name}" unless methods.uniq.size == methods.size
    io << "    # `" << c_name << "`\n"
    io << "    enum " << name << '\n'
    methods.each { |method| io << "      " << method << '\n' }
    io << "    end\n"
  end
  io << "  end\n\n"
  io << "  # Interface IDs for `QueryInterface` and creation functions.\n"
  io << "  module IID\n"
  INTERFACES.each do |c_name, name|
    m = guids[c_name]? || raise "missing IID for #{c_name}"
    bytes = m[5].split(',').map(&.strip).reject(&.empty?)
    io << "    " << name << " = LibD3D12::GUID.new(data1: " << m[2] << "_u32, data2: " << m[3] << "_u16, data3: " << m[4]
    io << "_u16, data4: StaticArray[" << bytes.join(", ") { |byte| "#{byte}_u8" } << "])\n"
  end
  io << "  end\n"
  io << "end\n"
end

Dir.mkdir_p(OUT)
File.write(File.join(OUT, "enums.cr"), enums)
File.write(File.join(OUT, "interfaces.cr"), interfaces)
puts "Wrote #{ENUMS.size} enums and #{INTERFACES.size} interfaces to #{OUT}"
Process.run("crystal", ["tool", "format", OUT], output: STDOUT, error: STDERR)
