module D3D12
  # HLSL compilation with `D3DCompile` (d3dcompiler_47.dll, part of Windows).
  module Compiler
    DEFAULT_FLAGS = LibD3D12::D3DCOMPILE_ENABLE_STRICTNESS | LibD3D12::D3DCOMPILE_OPTIMIZATION_LEVEL3

    # Compiles *source* to DXBC for *target* (such as `"vs_5_1"` or
    # `"ps_5_1"`), starting at *entry*. Raises `CompileError` with the
    # compiler's diagnostics on failure.
    def self.compile(source : String, entry : String, target : String, *, name : String = "shader.hlsl",
                     defines : Hash(String, String) = {} of String => String, flags : UInt32 = DEFAULT_FLAGS) : Blob
      macros = defines.map { |key, value| LibD3D12::ShaderMacro.new(name: key.to_unsafe, definition: value.to_unsafe) }
      macros << LibD3D12::ShaderMacro.new
      hr = LibD3D12.d3d_compile(source.to_unsafe.as(Void*), LibC::SizeT.new(source.bytesize), name, macros.to_unsafe, nil,
        entry, target, flags, 0_u32, out code, out errors)
      diagnostics = errors.null? ? "" : Blob.new(errors).to_s
      if hr < 0
        Blob.new(code).release unless code.null?
        raise CompileError.new(hr, diagnostics)
      end
      Blob.new(code)
    end

    # Like `.compile`, returning a copy of the bytecode.
    def self.compile_bytes(source : String, entry : String, target : String, **options) : Bytes
      blob = compile(source, entry, target, **options)
      begin
        blob.to_bytes
      ensure
        blob.release
      end
    end
  end
end
