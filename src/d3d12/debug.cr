module D3D12
  # `ID3D12Debug`.
  class Debug < COMObject
    def self.iid : LibD3D12::GUID
      IID::Debug
    end

    def enable_debug_layer : Nil
      vcall(VTable::Debug::EnableDebugLayer, Proc(Void*, Nil))
    end
  end

  # Enables the Direct3D 12 debug layer for devices created afterwards.
  # Returns `false` when the layer is not installed (it ships with the
  # Windows "Graphics Tools" optional feature).
  def self.enable_debug_layer : Bool
    iid = IID::Debug
    hr = LibD3D12.get_debug_interface(pointerof(iid), out ptr)
    return false if hr < 0 || ptr.null?
    debug = Debug.new(ptr)
    debug.enable_debug_layer
    debug.release
    true
  end

  # A debug-layer message.
  record Message, severity : MessageSeverity, category : MessageCategory, id : Int32, description : String do
    def to_s(io : IO) : Nil
      io << severity << ": " << description
    end
  end

  # `ID3D12InfoQueue`: messages recorded by the debug layer.
  class InfoQueue < COMObject
    def self.iid : LibD3D12::GUID
      IID::InfoQueue
    end

    def stored_message_count : UInt64
      vcall(VTable::InfoQueue::GetNumStoredMessages, Proc(Void*, UInt64))
    end

    # Copies the stored messages.
    def messages : Array(Message)
      Array(Message).new(stored_message_count.to_i) { |index| message(index.to_u64) }
    end

    def clear : Nil
      vcall(VTable::InfoQueue::ClearStoredMessages, Proc(Void*, Nil))
    end

    # Copies and clears the stored messages.
    def drain : Array(Message)
      drained = messages
      clear
      drained
    end

    private def message(index : UInt64) : Message
      length = LibC::SizeT.new(0)
      hr = vcall(VTable::InfoQueue::GetMessage, Proc(Void*, UInt64, LibD3D12::Message*, LibC::SizeT*, Int32), index, Pointer(LibD3D12::Message).null, pointerof(length))
      D3D12.check(hr, "ID3D12InfoQueue::GetMessage")
      buffer = Bytes.new(length)
      native = buffer.to_unsafe.as(LibD3D12::Message*)
      hr = vcall(VTable::InfoQueue::GetMessage, Proc(Void*, UInt64, LibD3D12::Message*, LibC::SizeT*, Int32), index, native, pointerof(length))
      D3D12.check(hr, "ID3D12InfoQueue::GetMessage")
      text = native.value.description
      description = text.null? ? "" : String.new(text, Math.max(native.value.description_byte_length.to_i - 1, 0))
      Message.new(native.value.severity, native.value.category, native.value.id, description)
    end
  end
end
