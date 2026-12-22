# CMS open data: muons of 2012

`Run2012BC_DoubleMuParked_Muons_100k.root` holds the muons of 100,000 real proton-proton collision events, recorded
by the CMS experiment at the LHC of CERN in 2012. It is the first 100,000 entries of a larger file of the CERN Open
Data Portal.

## Source

- Record: [CERN Open Data Portal, record 12341](https://opendata.cern.ch/record/12341)
- DOI: [10.7483/OPENDATA.CMS.LVG5.QT81](https://doi.org/10.7483/OPENDATA.CMS.LVG5.QT81)
- Experiment: CMS, data of Run2012B and Run2012C
- Original file: [Run2012BC_DoubleMuParked_Muons.root](https://opendata.cern.ch/eos/opendata/cms/derived-data/AOD2NanoAODOutreachTool/Run2012BC_DoubleMuParked_Muons.root),
  61,540,413 events, 2,244,449,133 bytes

Cite as:

> Wunsch, Stefan; (2019). DoubleMuParked dataset from 2012 in NanoAOD format reduced on muons. CERN Open Data Portal.
> DOI: [10.7483/OPENDATA.CMS.LVG5.QT81](https://doi.org/10.7483/OPENDATA.CMS.LVG5.QT81)

## Licence

The data are released under
[Creative Commons Zero v1.0 Universal (CC0-1.0)](https://creativecommons.org/publicdomain/zero/1.0/). The portal asks
that the DOI be cited. Neither CMS nor CERN endorses works produced using these data.

## The file

- Size: 3,853,681 bytes
- SHA-256: `1e08e203e1a823f3b1db50d039e1009e514fd77c8550f35d08d955bf21e93725`
- Format: one TTree, `Events`, 100,000 entries, 235,286 muons, zlib level 6

| Branch | Type | Holds |
|---|---|---|
| nMuon | int32 | number of muons in the event |
| Muon_pt | float32[nMuon] | transverse momentum in GeV |
| Muon_eta | float32[nMuon] | pseudorapidity |
| Muon_phi | float32[nMuon] | azimuth in radians |
| Muon_mass | float32[nMuon] | mass in GeV |
| Muon_charge | int32[nMuon] | charge, 1 or -1 |

## How it was cut

The portal has the original only as one file of 2.2 GB. The script below reads its first 100,000 entries over HTTPS and
writes them to a new file; no event is selected and no value is changed. `nMuon` is uint32 in the original and int32
here, because uproot writes counters that way. All six branches were compared with the original and are equal.

Run with Python 3.12, uproot 5.7.9 and awkward 2.15.1
(`python3 -m pip install uproot awkward requests aiohttp fsspec`):

    python3 cut.py Run2012BC_DoubleMuParked_Muons_100k.root

A new run gives the same values but another SHA-256, since a ROOT file holds the time it was written. `cut.py`:

```python
import sys

import awkward as ak
import uproot

SOURCE = ("https://opendata.cern.ch/eos/opendata/cms/derived-data/"
          "AOD2NanoAODOutreachTool/Run2012BC_DoubleMuParked_Muons.root")
EVENTS = 100000
FIELDS = ["pt", "eta", "phi", "mass", "charge"]

with uproot.open(SOURCE) as source:
    a = source["Events"].arrays(
        ["nMuon"] + ["Muon_" + f for f in FIELDS], entry_stop=EVENTS)
muon = ak.zip({f: a["Muon_" + f] for f in FIELDS})
assert len(a) == EVENTS and ak.all(ak.num(muon) == a["nMuon"])
with uproot.recreate(sys.argv[1], compression=uproot.ZLIB(6)) as out:
    out.mktree("Events", {"Muon": muon.type.content}, title="Events")
    out["Events"].extend({"Muon": muon})
```
