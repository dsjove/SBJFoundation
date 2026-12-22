/// Collect explicitly typed static constants in declaration order. No registration or I/O.
@attached(member, names: named(outputs))
public macro OutputProfile() = #externalMacro(module: "IoTByJovePlugin", type: "OutputProfileMacro")
