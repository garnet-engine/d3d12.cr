module D3D12
  # `ID3D12Resource`: a buffer or texture.
  class Resource < COMObject
    def self.iid : LibD3D12::GUID
      IID::Resource
    end

    def desc : LibD3D12::ResourceDesc
      native = LibD3D12::ResourceDesc.new
      vcall(VTable::Resource::GetDesc, Proc(Void*, LibD3D12::ResourceDesc*, LibD3D12::ResourceDesc*), pointerof(native))
      native
    end

    # GPU virtual address of a buffer, for vertex, index and constant views.
    def gpu_virtual_address : UInt64
      vcall(VTable::Resource::GetGPUVirtualAddress, Proc(Void*, UInt64))
    end

    # Maps *subresource* of an upload or readback resource. *read_range*
    # names the bytes the CPU will read; `nil` means all of them.
    def map(subresource : Int = 0, read_range : Range(Int, Int)? = nil) : Void*
      range = read_range ? LibD3D12::Range.new(range_begin: read_range.begin, range_end: read_range.end) : LibD3D12::Range.new
      range_pointer = read_range ? pointerof(range) : Pointer(LibD3D12::Range).null
      data = Pointer(Void).null
      hr = vcall(VTable::Resource::Map, Proc(Void*, UInt32, LibD3D12::Range*, Void**, Int32), subresource.to_u32, range_pointer, pointerof(data))
      D3D12.check(hr, "ID3D12Resource::Map")
      data
    end

    # Unmaps *subresource*. *written_range* names the bytes the CPU wrote;
    # `nil` means all of them.
    def unmap(subresource : Int = 0, written_range : Range(Int, Int)? = nil) : Nil
      range = written_range ? LibD3D12::Range.new(range_begin: written_range.begin, range_end: written_range.end) : LibD3D12::Range.new
      range_pointer = written_range ? pointerof(range) : Pointer(LibD3D12::Range).null
      vcall(VTable::Resource::Unmap, Proc(Void*, UInt32, LibD3D12::Range*, Nil), subresource.to_u32, range_pointer)
    end

    # Copies *data* into an upload-heap buffer at *offset*.
    def write(data : Bytes, offset : Int = 0) : Nil
      pointer = map(0, 0...0)
      begin
        (pointer.as(UInt8*) + offset).copy_from(data.to_unsafe, data.size)
      ensure
        unmap(0, offset...(offset + data.size))
      end
    end

    # Copies *size* bytes at *offset* out of a readback-heap buffer.
    def read(size : Int, offset : Int = 0) : Bytes
      bytes = Bytes.new(size)
      pointer = map(0, offset...(offset + size))
      begin
        bytes.to_unsafe.copy_from(pointer.as(UInt8*) + offset, size)
      ensure
        unmap(0, 0...0)
      end
      bytes
    end
  end

  # A copy location naming subresource *index* of a texture.
  def self.subresource_location(resource : Resource, index : Int = 0) : LibD3D12::TextureCopyLocation
    location = LibD3D12::TextureCopyLocationUnion.new
    location.subresource_index = index.to_u32
    LibD3D12::TextureCopyLocation.new(resource: resource.to_unsafe, type: TextureCopyType::SubresourceIndex, location: location)
  end

  # A copy location naming texture data laid out in a buffer.
  def self.footprint_location(buffer : Resource, footprint : LibD3D12::PlacedSubresourceFootprint) : LibD3D12::TextureCopyLocation
    location = LibD3D12::TextureCopyLocationUnion.new
    location.placed_footprint = footprint
    LibD3D12::TextureCopyLocation.new(resource: buffer.to_unsafe, type: TextureCopyType::PlacedFootprint, location: location)
  end

  # A transition barrier for *resource*.
  def self.transition_barrier(resource : Resource, before : ResourceStates, after : ResourceStates,
                              subresource : UInt32 = LibD3D12::D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES) : LibD3D12::ResourceBarrier
    barrier = LibD3D12::ResourceBarrierUnion.new
    barrier.transition = LibD3D12::ResourceTransitionBarrier.new(resource: resource.to_unsafe, subresource: subresource, state_before: before, state_after: after)
    LibD3D12::ResourceBarrier.new(type: ResourceBarrierType::Transition, flags: ResourceBarrierFlags::None, barrier: barrier)
  end

  # A UAV barrier for *resource*, or for all UAV accesses when `nil`.
  def self.uav_barrier(resource : Resource? = nil) : LibD3D12::ResourceBarrier
    barrier = LibD3D12::ResourceBarrierUnion.new
    barrier.uav = LibD3D12::ResourceUAVBarrier.new(resource: unsafe(resource))
    LibD3D12::ResourceBarrier.new(type: ResourceBarrierType::Uav, flags: ResourceBarrierFlags::None, barrier: barrier)
  end
end
