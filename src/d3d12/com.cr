module D3D12
  # Base class for COM interface wrappers.
  #
  # A wrapper owns one COM reference. `#release` (or `#close`) drops it once;
  # later calls raise `ReleasedError`. A wrapper the program never releases
  # drops its reference when garbage collected; Direct3D 12 and DXGI objects
  # are free-threaded, so the finalizer may run on any thread. Keep wrappers
  # alive (or released only after a fence wait) while the GPU still uses them.
  abstract class COMObject
    @ptr : Void*

    # Takes ownership of one reference to *ptr*, which must not be null.
    def initialize(ptr : Void*)
      raise ArgumentError.new("#{self.class.name}: null COM pointer") if ptr.null?
      @ptr = ptr
    end

    # Wraps *ptr* after adding a reference, for pointers the caller does not own.
    def self.borrow(ptr : Void*) : self
      COMObject.add_ref(ptr) unless ptr.null?
      new(ptr)
    end

    # The interface pointer. Raises `ReleasedError` after `#release`.
    def to_unsafe : Void*
      ptr = @ptr
      raise ReleasedError.new("#{self.class.name} has been released") if ptr.null?
      ptr
    end

    def released? : Bool
      @ptr.null?
    end

    # Drops this wrapper's reference. Repeated calls have no effect.
    def release : Nil
      ptr = @ptr
      return if ptr.null?
      @ptr = Pointer(Void).null
      COMObject.release(ptr)
    end

    # :ditto:
    def close : Nil
      release
    end

    def finalize
      release
    end

    # Queries for interface *type*, returning a new owning wrapper or `nil`
    # when the object does not implement it.
    def query?(type : T.class) : T? forall T
      iid = T.iid
      ptr = Pointer(Void).null
      hr = vcall(0, Proc(Void*, LibD3D12::GUID*, Void**, Int32), pointerof(iid), pointerof(ptr))
      hr < 0 || ptr.null? ? nil : T.new(ptr)
    end

    # Like `#query?` but raises `Error` when the interface is missing.
    def query(type : T.class) : T forall T
      iid = T.iid
      ptr = Pointer(Void).null
      hr = vcall(0, Proc(Void*, LibD3D12::GUID*, Void**, Int32), pointerof(iid), pointerof(ptr))
      D3D12.check(hr, "#{self.class.name}::QueryInterface(#{T.name})")
      T.new(ptr)
    end

    def self.add_ref(ptr : Void*) : UInt32
      Proc(Void*, UInt32).new(ptr.as(Void**).value.as(Void**)[1], Pointer(Void).null).call(ptr)
    end

    def self.release(ptr : Void*) : UInt32
      Proc(Void*, UInt32).new(ptr.as(Void**).value.as(Void**)[2], Pointer(Void).null).call(ptr)
    end

    # Calls vtable slot *slot* (an `Int32` or a `VTable` enum member) with
    # the interface pointer followed by *args*. *proc_type* is the C
    # signature with the interface pointer as its first parameter.
    macro vcall(slot, proc_type, *args)
      %this = to_unsafe
      %slot = {{ slot }}
      %index = %slot.is_a?(Int32) ? %slot : %slot.value
      %fn = {{ proc_type }}.new(%this.as(Void**).value.as(Void**)[%index], Pointer(Void).null)
      {% if args.empty? %}
        %fn.call(%this)
      {% else %}
        %fn.call(%this, {{ args.splat }})
      {% end %}
    end
  end
end
