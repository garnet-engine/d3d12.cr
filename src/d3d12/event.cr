module D3D12
  # A Win32 auto-reset event, used to wait for fences on the CPU.
  class Event
    @handle : Void*

    def initialize
      @handle = LibD3D12Kernel.create_event_w(nil, 0, 0, nil)
      raise Error.new(-2147467259, "CreateEventW") if @handle.null?
    end

    def to_unsafe : Void*
      handle = @handle
      raise ReleasedError.new("D3D12::Event has been closed") if handle.null?
      handle
    end

    # Waits until the event is signalled. Returns `false` on timeout.
    def wait(timeout : Time::Span? = nil) : Bool
      milliseconds = timeout ? timeout.total_milliseconds.clamp(0, LibD3D12Kernel::INFINITE - 1).to_u32 : LibD3D12Kernel::INFINITE
      result = LibD3D12Kernel.wait_for_single_object(to_unsafe, milliseconds)
      return true if result == LibD3D12Kernel::WAIT_OBJECT_0
      return false if result == LibD3D12Kernel::WAIT_TIMEOUT
      raise Error.new(-2147467259, "WaitForSingleObject")
    end

    def closed? : Bool
      @handle.null?
    end

    def close : Nil
      handle = @handle
      return if handle.null?
      @handle = Pointer(Void).null
      LibD3D12Kernel.close_handle(handle)
    end

    def finalize
      close
    end
  end
end
