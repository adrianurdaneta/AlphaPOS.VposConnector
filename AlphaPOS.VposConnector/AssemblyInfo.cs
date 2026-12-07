using System.Reflection;
using System.Runtime.InteropServices;

[assembly: AssemblyTitle("AlphaPOS.VposConnector")]
[assembly: AssemblyDescription("COM-visible connector for AlphaPOS to call VPOS REST API")]
[assembly: AssemblyCompany("MegaSoft Integrations")]
[assembly: AssemblyProduct("AlphaPOS.VposConnector")]

// AssemblyVersion is the assembly identity that the per-machine COM registration
// records (InprocServer32\Assembly) when the DLL is registered with /codebase.
// It must stay 0.0.0.0 so updating the DLL by copying it never invalidates an
// existing registration on a terminal. Bump the versions below instead.
[assembly: AssemblyVersion("0.0.0.0")]

// Visible version. AssemblyFileVersion shows up in the Windows file properties;
// AssemblyInformationalVersion is what the COM method GetVersion() reports.
[assembly: AssemblyFileVersion("1.0.0.0")]
[assembly: AssemblyInformationalVersion("1.0.0")]
[assembly: ComVisible(true)]
[assembly: Guid("3F2C7A6D-9E66-4D80-B5A2-AB1F2C6E4D7F")]