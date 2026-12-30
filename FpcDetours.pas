unit FpcDetours;

// Free Pascal cannot choose between the overloads of DDetours.InterceptCreate when the target is
// given as @Function. List this unit after DDetours.

interface

function InterceptCreate(target, hook, param: pointer): pointer;

implementation

uses
  DDetours;

function InterceptCreate(target, hook, param: pointer): pointer;
begin
  result := DDetours.InterceptCreate(pointer(target), pointer(hook), pointer(param), DefaultInterceptOptions);
end;

end.
