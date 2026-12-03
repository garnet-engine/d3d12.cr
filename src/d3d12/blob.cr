module D3D12
  # `ID3DBlob`: bytes returned by the shader compiler and root signature
  # serializer.
  class Blob < COMObject
    def self.iid : LibD3D12::GUID
      IID::Blob
    end

    def pointer : Void*
      vcall(VTable::Blob::GetBufferPointer, Proc(Void*, Void*))
    end

    def size : Int32
      vcall(VTable::Blob::GetBufferSize, Proc(Void*, LibC::SizeT)).to_i32
    end

    # The blob's bytes, borrowed: valid until the blob is released.
    def to_slice : Bytes
      Bytes.new(pointer.as(UInt8*), size, read_only: true)
    end

    # A copy of the blob's bytes.
    def to_bytes : Bytes
      to_slice.dup
    end

    # The blob as text without trailing NULs, for diagnostics.
    def to_s(io : IO) : Nil
      slice = to_slice
      length = slice.size
      while length > 0 && slice[length - 1] == 0
        length -= 1
      end
      io.write_string(slice[0, length])
    end
  end
end
