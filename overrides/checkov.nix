# checkov with ecdsa's insecure mark waived inside its closure, so it evaluates again.
#
# nixpkgs marks python ecdsa insecure (CVE-2024-23342, a timing side channel
# when signing), so checkov refuses to evaluate. checkov imports ecdsa only
# in checkov/common/external_checks/verification, to verify NIST P-256
# signatures of external checks against public keys: no secret key is
# involved. The waiver applies to the ecdsa in checkov's Python, not to
# pkgs.python3Packages.ecdsa.
{ final, prev }:
let
  python = prev.python3.override {
    self = python;
    packageOverrides = _: pyprev: {
      ecdsa = pyprev.ecdsa.overridePythonAttrs (old: {
        meta = old.meta // {
          knownVulnerabilities = [ ];
        };
      });
    };
  };
in
prev.checkov.override { python3 = python; }
