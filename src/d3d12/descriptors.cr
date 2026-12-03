module D3D12
  alias CPUDescriptorHandle = LibD3D12::CPUDescriptorHandle
  alias GPUDescriptorHandle = LibD3D12::GPUDescriptorHandle

  # `ID3D12DescriptorHeap`, with handle arithmetic.
  class DescriptorHeap < COMObject
    # Byte distance between consecutive descriptors.
    getter increment : UInt32

    def self.iid : LibD3D12::GUID
      IID::DescriptorHeap
    end

    def initialize(ptr : Void*, @increment : UInt32)
      super(ptr)
    end

    # Wraps a heap pointer, reading the increment from *device*.
    def self.new(ptr : Void*, device : Device) : self
      heap = allocate
      heap.initialize_from(ptr, device)
      heap
    end

    protected def initialize_from(ptr : Void*, device : Device)
      initialize(ptr, 0_u32)
      @increment = device.descriptor_increment(desc.type)
    end

    def desc : LibD3D12::DescriptorHeapDesc
      native = LibD3D12::DescriptorHeapDesc.new
      vcall(VTable::DescriptorHeap::GetDesc, Proc(Void*, LibD3D12::DescriptorHeapDesc*, LibD3D12::DescriptorHeapDesc*), pointerof(native))
      native
    end

    def size : Int32
      desc.num_descriptors.to_i32
    end

    def cpu_start : CPUDescriptorHandle
      handle = CPUDescriptorHandle.new
      vcall(VTable::DescriptorHeap::GetCPUDescriptorHandleForHeapStart, Proc(Void*, CPUDescriptorHandle*, CPUDescriptorHandle*), pointerof(handle))
      handle
    end

    # Only shader-visible heaps have GPU handles.
    def gpu_start : GPUDescriptorHandle
      handle = GPUDescriptorHandle.new
      vcall(VTable::DescriptorHeap::GetGPUDescriptorHandleForHeapStart, Proc(Void*, GPUDescriptorHandle*, GPUDescriptorHandle*), pointerof(handle))
      handle
    end

    # CPU handle of descriptor *index*.
    def cpu_handle(index : Int) : CPUDescriptorHandle
      CPUDescriptorHandle.new(ptr: cpu_start.ptr + index.to_u64 * @increment)
    end

    # GPU handle of descriptor *index* in a shader-visible heap.
    def gpu_handle(index : Int) : GPUDescriptorHandle
      GPUDescriptorHandle.new(ptr: gpu_start.ptr + index.to_u64 * @increment)
    end
  end
end
