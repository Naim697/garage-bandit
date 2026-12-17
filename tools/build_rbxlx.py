#!/usr/bin/env python3
"""Régénère GARAGE-BANDIT.rbxlx à partir des scripts Luau de src/.

Le fichier produit contient :
- Workspace : Sol (900x900) + SpawnLocation
- ServerScriptService > GameServer (Script)
- StarterPlayer > StarterPlayerScripts > ClientMain (LocalScript)

Usage : python3 tools/build_rbxlx.py  (à la racine du dépôt)
"""

import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "GARAGE-BANDIT.rbxlx")

with open(os.path.join(SRC, "GameServer.server.lua"), encoding="utf-8") as f:
    server_src = f.read()
with open(os.path.join(SRC, "ClientMain.client.lua"), encoding="utf-8") as f:
    client_src = f.read()

for name, src in (("GameServer.server.lua", server_src), ("ClientMain.client.lua", client_src)):
    if "]]>" in src:
        raise SystemExit(f"Erreur : {name} contient ']]>' (incompatible CDATA)")


def script_item(class_name, name, source, referent):
    return f'''\t\t<Item class="{class_name}" referent="{referent}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">{name}</string>
\t\t\t\t<bool name="Disabled">false</bool>
\t\t\t\t<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>
\t\t\t</Properties>
\t\t</Item>
'''


body = f'''<roblox version="4">
\t<Item class="Workspace" referent="RBX_WS">
\t\t<Properties>
\t\t\t<string name="Name">Workspace</string>
\t\t</Properties>
\t\t<Item class="Part" referent="RBX_SOL">
\t\t\t<Properties>
\t\t\t\t<string name="Name">Sol</string>
\t\t\t\t<bool name="Anchored">true</bool>
\t\t\t\t<bool name="Locked">true</bool>
\t\t\t\t<Color3uint8 name="Color3uint8">4285174864</Color3uint8>
\t\t\t\t<Vector3 name="size">
\t\t\t\t\t<X>900</X>
\t\t\t\t\t<Y>1</Y>
\t\t\t\t\t<Z>900</Z>
\t\t\t\t</Vector3>
\t\t\t\t<CoordinateFrame name="CFrame">
\t\t\t\t\t<X>0</X>
\t\t\t\t\t<Y>-0.5</Y>
\t\t\t\t\t<Z>0</Z>
\t\t\t\t\t<R00>1</R00>
\t\t\t\t\t<R01>0</R01>
\t\t\t\t\t<R02>0</R02>
\t\t\t\t\t<R10>0</R10>
\t\t\t\t\t<R11>1</R11>
\t\t\t\t\t<R12>0</R12>
\t\t\t\t\t<R20>0</R20>
\t\t\t\t\t<R21>0</R21>
\t\t\t\t\t<R22>1</R22>
\t\t\t\t</CoordinateFrame>
\t\t\t</Properties>
\t\t</Item>
\t\t<Item class="SpawnLocation" referent="RBX_SPAWN">
\t\t\t<Properties>
\t\t\t\t<string name="Name">SpawnLocation</string>
\t\t\t\t<bool name="Anchored">true</bool>
\t\t\t\t<bool name="Neutral">true</bool>
\t\t\t\t<Vector3 name="size">
\t\t\t\t\t<X>14</X>
\t\t\t\t\t<Y>1</Y>
\t\t\t\t\t<Z>14</Z>
\t\t\t\t</Vector3>
\t\t\t\t<CoordinateFrame name="CFrame">
\t\t\t\t\t<X>0</X>
\t\t\t\t\t<Y>0.5</Y>
\t\t\t\t\t<Z>0</Z>
\t\t\t\t\t<R00>1</R00>
\t\t\t\t\t<R01>0</R01>
\t\t\t\t\t<R02>0</R02>
\t\t\t\t\t<R10>0</R10>
\t\t\t\t\t<R11>1</R11>
\t\t\t\t\t<R12>0</R12>
\t\t\t\t\t<R20>0</R20>
\t\t\t\t\t<R21>0</R21>
\t\t\t\t\t<R22>1</R22>
\t\t\t\t</CoordinateFrame>
\t\t\t</Properties>
\t\t</Item>
\t</Item>
\t<Item class="ReplicatedStorage" referent="RBX_RS">
\t\t<Properties>
\t\t\t<string name="Name">ReplicatedStorage</string>
\t\t</Properties>
\t</Item>
\t<Item class="ServerScriptService" referent="RBX_SSS">
\t\t<Properties>
\t\t\t<string name="Name">ServerScriptService</string>
\t\t</Properties>
{script_item("Script", "GameServer", server_src, "RBX_SRV")}\t</Item>
\t<Item class="StarterPlayer" referent="RBX_SP">
\t\t<Properties>
\t\t\t<string name="Name">StarterPlayer</string>
\t\t</Properties>
\t\t<Item class="StarterPlayerScripts" referent="RBX_SPS">
\t\t\t<Properties>
\t\t\t\t<string name="Name">StarterPlayerScripts</string>
\t\t\t</Properties>
{script_item("LocalScript", "ClientMain", client_src, "RBX_CLI")}\t\t</Item>
\t</Item>
</roblox>
'''

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write(body)

# Auto-vérification : le XML produit doit être analysable et contenir les 2 scripts.
import xml.etree.ElementTree as ET

root = ET.fromstring(open(OUT, encoding="utf-8").read())
embedded = re.findall(
    r'<ProtectedString name="Source"><!\[CDATA\[(.*?)\]\]></ProtectedString>',
    open(OUT, encoding="utf-8").read(), re.S)
assert len(embedded) == 2, "2 scripts attendus"
assert embedded[0] == server_src and embedded[1] == client_src, "sources incohérentes"
print(f"OK: {OUT} ({os.path.getsize(OUT)} octets, XML valide, 2 scripts embarqués)")
