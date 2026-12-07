using System;
using System.Reflection;
using System.Text.RegularExpressions;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace AlphaPOS.VposConnector.Tests
{
    [TestClass]
    public class VposConnectorTests
    {
        [TestMethod]
        public void GetVersion_ReportsDeclaredInformationalVersion()
        {
            var connector = new VposConnector();

            var attribute = typeof(VposConnector).Assembly
                .GetCustomAttribute<AssemblyInformationalVersionAttribute>();

            Assert.IsNotNull(attribute, "La DLL no declara AssemblyInformationalVersion.");
            Assert.AreEqual(attribute.InformationalVersion, connector.GetVersion());
        }

        [TestMethod]
        public void GetVersion_IsSemanticVersionAndNotPlaceholder()
        {
            var connector = new VposConnector();

            var version = connector.GetVersion();

            Assert.IsNotNull(version, "GetVersion devolvio null.");
            StringAssert.Matches(version, new Regex(@"^\d+\.\d+\.\d+(-[0-9A-Za-z.\-]+)?$"), "GetVersion debe devolver un semver tipo MAJOR.MINOR.PATCH.");
            Assert.AreNotEqual("0.0.0", version, "GetVersion sigue devolviendo el placeholder sin versionar.");
        }

        [TestMethod]
        public void AssemblyIdentity_StaysVersionZero()
        {
            // Cada terminal guarda InprocServer32\Assembly con esta identidad exacta:
            // "AlphaPOS.VposConnector, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null".
            // Cambiar AssemblyVersion invalida la registracion COM ya desplegada.
            var name = typeof(VposConnector).Assembly.GetName();

            Assert.AreEqual(new Version(0, 0, 0, 0), name.Version,
                "Cambiar AssemblyVersion invalida la registracion COM existente en las terminales.");
            Assert.AreEqual(
                "AlphaPOS.VposConnector, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null",
                name.FullName);
        }

        [TestMethod]
        public void AssemblyFileVersion_IsDeclared()
        {
            var fileVersion = typeof(VposConnector).Assembly
                .GetCustomAttribute<AssemblyFileVersionAttribute>();

            Assert.IsNotNull(fileVersion, "Falta AssemblyFileVersion: la version no es visible en las propiedades del archivo.");
            StringAssert.Matches(fileVersion.Version, new Regex(@"^\d+\.\d+\.\d+\.\d+$"),
                "AssemblyFileVersion debe tener el formato MAJOR.MINOR.PATCH.BUILD.");
        }
    }
}
