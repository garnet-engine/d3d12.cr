module D3D12
  # A failed HRESULT from Direct3D 12, DXGI or the shader compiler.
  class Error < Exception
    # Well-known HRESULT names, for messages.
    NAMES = {
      0x80004001_u32 => "E_NOTIMPL",
      0x80004002_u32 => "E_NOINTERFACE",
      0x80004003_u32 => "E_POINTER",
      0x80004005_u32 => "E_FAIL",
      0x8007000e_u32 => "E_OUTOFMEMORY",
      0x80070057_u32 => "E_INVALIDARG",
      0x887a0001_u32 => "DXGI_ERROR_INVALID_CALL",
      0x887a0002_u32 => "DXGI_ERROR_NOT_FOUND",
      0x887a0004_u32 => "DXGI_ERROR_UNSUPPORTED",
      0x887a0005_u32 => "DXGI_ERROR_DEVICE_REMOVED",
      0x887a0006_u32 => "DXGI_ERROR_DEVICE_HUNG",
      0x887a0007_u32 => "DXGI_ERROR_DEVICE_RESET",
      0x887a000a_u32 => "DXGI_ERROR_WAS_STILL_DRAWING",
      0x887a0020_u32 => "DXGI_ERROR_DRIVER_INTERNAL_ERROR",
      0x887a0022_u32 => "DXGI_ERROR_NOT_CURRENTLY_AVAILABLE",
      0x887e0001_u32 => "D3D12_ERROR_ADAPTER_NOT_FOUND",
      0x887e0002_u32 => "D3D12_ERROR_DRIVER_VERSION_MISMATCH",
    }

    # The HRESULT as returned (negative for failures).
    getter code : Int32
    # The operation that failed, such as `"ID3D12Device::CreateFence"`.
    getter operation : String

    def initialize(@code : Int32, @operation : String, detail : String? = nil)
      text = "#{@operation} failed: #{name} (0x#{hresult.to_s(16).rjust(8, '0')})"
      if system = D3D12::Error.system_message(@code)
        text += ": #{system}"
      end
      text += "\n#{detail}" if detail && !detail.empty?
      super(text)
    end

    # The HRESULT as an unsigned value, as Windows documentation prints it.
    def hresult : UInt32
      @code.to_u32!
    end

    # The symbolic HRESULT name, or `"HRESULT"` when unknown.
    def name : String
      NAMES[hresult]? || "HRESULT"
    end

    # Reports whether the GPU device was lost (removed, hung or reset).
    def device_lost? : Bool
      hresult.in?(0x887a0005_u32, 0x887a0006_u32, 0x887a0007_u32)
    end

    # The system's description of *code*, when Windows has one.
    def self.system_message(code : Int32) : String?
      {% if flag?(:win32) %}
        buffer = Slice(UInt16).new(512)
        flags = LibD3D12Kernel::FORMAT_MESSAGE_FROM_SYSTEM | LibD3D12Kernel::FORMAT_MESSAGE_IGNORE_INSERTS
        length = LibD3D12Kernel.format_message_w(flags, nil, code.to_u32!, 0, buffer, buffer.size.to_u32, nil)
        return nil if length == 0
        String.from_utf16(buffer[0, length]).strip
      {% else %}
        nil
      {% end %}
    end
  end

  # Raised by `Compiler.compile` with the compiler's diagnostics.
  class CompileError < Error
    getter diagnostics : String

    def initialize(code : Int32, @diagnostics : String)
      super(code, "D3DCompile", @diagnostics)
    end
  end

  # Raised when a released wrapper is used.
  class ReleasedError < Exception
  end

  # Raises `Error` unless *hr* indicates success.
  @[AlwaysInline]
  def self.check(hr : Int32, operation : String, detail : String? = nil) : Nil
    raise Error.new(hr, operation, detail) if hr < 0
  end
end
