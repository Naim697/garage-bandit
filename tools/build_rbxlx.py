#!/usr/bin/env python3
"""Génère GARAGE-BANDIT.rbxlx (format minimal standard, compatible Studio)."""

SRC = "/workspace/GARAGE-BANDIT/src"
OUT = "/workspace/GARAGE-BANDIT.rbxlx"


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def load(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def color_uint(r, g, b):
    return str(0xFF000000 | (r << 16) | (g << 8) | b)


def script_item(class_name, name, source, referent):
    return f'''\t<Item class="{class_name}" referent="{referent}">
\t\t<Properties>
\t\t\t<bool name="Disabled">false</bool>
\t\t\t<string name="Name">{name}</string>
\t\t\t<ProtectedString name="Source">{cdata(source)}</ProtectedString>
\t\t</Properties>
\t</Item>'''


GROUND_COLOR = color_uint(106, 148, 80)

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
\t\t\t\t<Color3uint8 name="Color3uint8">{GROUND_COLOR}</Color3uint8>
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
{script_item("Script", "GameServer", load(f"{SRC}/GameServer.server.lua"), "RBX_SRV")}
\t</Item>
\t<Item class="StarterPlayer" referent="RBX_SP">
\t\t<Properties>
\t\t\t<string name="Name">StarterPlayer</string>
\t\t</Properties>
\t\t<Item class="StarterPlayerScripts" referent="RBX_SPS">
\t\t\t<Properties>
\t\t\t\t<string name="Name">StarterPlayerScripts</string>
\t\t\t</Properties>
{script_item("LocalScript", "ClientMain", load(f"{SRC}/ClientMain.client.lua"), "RBX_CLI")}
\t\t</Item>
\t</Item>
</roblox>
'''

with open(OUT, "w", encoding="utf-8") as f:
    f.write(body)

print(f"OK: {OUT}")
