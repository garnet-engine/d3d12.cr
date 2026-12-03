module D3D12
  # `ID3D12CommandQueue`.
  class CommandQueue < COMObject
    def self.iid : LibD3D12::GUID
      IID::CommandQueue
    end

    # Submits closed command lists in order.
    def execute(lists : Enumerable(GraphicsCommandList)) : Nil
      pointers = lists.map(&.to_unsafe).to_a
      return if pointers.empty?
      vcall(VTable::CommandQueue::ExecuteCommandLists, Proc(Void*, UInt32, Void**, Nil), pointers.size.to_u32, pointers.to_unsafe)
    end

    # :ditto:
    def execute(*lists : GraphicsCommandList) : Nil
      execute(lists.to_a)
    end

    # Sets *fence* to *value* once the GPU reaches this point.
    def signal(fence : Fence, value : UInt64) : Nil
      hr = vcall(VTable::CommandQueue::Signal, Proc(Void*, Void*, UInt64, Int32), fence.to_unsafe, value)
      D3D12.check(hr, "ID3D12CommandQueue::Signal")
    end

    # Makes the GPU wait until *fence* reaches *value*.
    def wait(fence : Fence, value : UInt64) : Nil
      hr = vcall(VTable::CommandQueue::Wait, Proc(Void*, Void*, UInt64, Int32), fence.to_unsafe, value)
      D3D12.check(hr, "ID3D12CommandQueue::Wait")
    end

    # Ticks per second of timestamp queries on this queue.
    def timestamp_frequency : UInt64
      frequency = 0_u64
      hr = vcall(VTable::CommandQueue::GetTimestampFrequency, Proc(Void*, UInt64*, Int32), pointerof(frequency))
      D3D12.check(hr, "ID3D12CommandQueue::GetTimestampFrequency")
      frequency
    end

    def desc : LibD3D12::CommandQueueDesc
      native = LibD3D12::CommandQueueDesc.new
      vcall(VTable::CommandQueue::GetDesc, Proc(Void*, LibD3D12::CommandQueueDesc*, LibD3D12::CommandQueueDesc*), pointerof(native))
      native
    end
  end

  # `ID3D12CommandAllocator`: memory for recorded commands.
  class CommandAllocator < COMObject
    def self.iid : LibD3D12::GUID
      IID::CommandAllocator
    end

    # Reclaims command memory. The GPU must have finished every command list
    # recorded with this allocator.
    def reset : Nil
      hr = vcall(VTable::CommandAllocator::Reset, Proc(Void*, Int32))
      D3D12.check(hr, "ID3D12CommandAllocator::Reset")
    end
  end

  # `ID3D12Fence`: a GPU/CPU synchronisation counter.
  class Fence < COMObject
    @event : Event? = nil

    def self.iid : LibD3D12::GUID
      IID::Fence
    end

    def completed_value : UInt64
      vcall(VTable::Fence::GetCompletedValue, Proc(Void*, UInt64))
    end

    # Sets the fence from the CPU.
    def signal(value : UInt64) : Nil
      hr = vcall(VTable::Fence::Signal, Proc(Void*, UInt64, Int32), value)
      D3D12.check(hr, "ID3D12Fence::Signal")
    end

    # Signals *event* when the fence reaches *value*.
    def set_event_on_completion(value : UInt64, event : Event) : Nil
      hr = vcall(VTable::Fence::SetEventOnCompletion, Proc(Void*, UInt64, Void*, Int32), value, event.to_unsafe)
      D3D12.check(hr, "ID3D12Fence::SetEventOnCompletion")
    end

    # Blocks the calling thread until the fence reaches *value*. Returns
    # `false` if *timeout* elapses first.
    def wait(value : UInt64, timeout : Time::Span? = nil) : Bool
      return true if completed_value >= value
      event = @event ||= Event.new
      set_event_on_completion(value, event)
      event.wait(timeout) || completed_value >= value
    end

    def release : Nil
      @event.try &.close
      @event = nil
      super
    end
  end

  # `ID3D12QueryHeap`.
  class QueryHeap < COMObject
    def self.iid : LibD3D12::GUID
      IID::QueryHeap
    end
  end

  # `ID3D12RootSignature`.
  class RootSignature < COMObject
    def self.iid : LibD3D12::GUID
      IID::RootSignature
    end
  end

  # `ID3D12PipelineState`.
  class PipelineState < COMObject
    def self.iid : LibD3D12::GUID
      IID::PipelineState
    end
  end
end
