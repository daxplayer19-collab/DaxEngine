@_exported import DaxEngine

/// Every optional component this consumer enabled, as the engine reports them at run time.
public let enabledOptionalComponents = DaxEngine.OptionalComponent.allCases.filter(\.isBuiltIn)
