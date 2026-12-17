#!/usr/bin/env python3
"""Génère GARAGE-BANDIT.rbxlx à partir des scripts Luau du projet."""

from xml.sax.saxutils import escape

SRC = "/workspace/GARAGE-BANDIT/src"
OUT = "/workspace/GARAGE-BANDIT.rbxlx"

with open(f"{SRC}/GameServer.server.lua", encoding="utf-8") as f:
    server_src = f.read()
with open(f"{SRC}/ClientMain.client.lua", encoding="utf-8") as f:
    client_src = f.read()

def script_item(class_name, name, source, referent):
    return f'''		<Item class="{class_name}" referent="{referent}">
			<Properties>
				<string name="Name">{escape(name)}</string>
				<string name="LinkedSource"><![CDATA[]]></string>
				<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>
				<bool name="Disabled">false</bool>
			</Properties>
		</Item>'''

body = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
	<Item class="Workspace" referent="RBX_WS">
		<Properties>
			<string name="Name">Workspace</string>
		</Properties>
		<Item class="Part" referent="RBX_SPAWN">
			<Properties>
				<string name="Name">SpawnLocation</string>
				<bool name="Anchored">true</bool>
				<bool name="Neutral">true</bool>
				<token name="TopSurface">0</token>
				<token name="BottomSurface">0</token>
				<Vector3 name="size">
					<X>14</X>
					<Y>1</Y>
					<Z>14</Z>
				</Vector3>
				<CoordinateFrame name="CFrame">
					<X>0</X>
					<Y>0.5</Y>
					<Z>40</Z>
					<R00>1</R00>
					<R01>0</R01>
					<R02>0</R02>
					<R10>0</R10>
					<R11>1</R11>
					<R12>0</R12>
					<R20>0</R20>
					<R21>0</R21>
					<R22>1</R22>
				</CoordinateFrame>
			</Properties>
		</Item>
	</Item>
	<Item class="ReplicatedStorage" referent="RBX_RS">
		<Properties>
			<string name="Name">ReplicatedStorage</string>
		</Properties>
	</Item>
	<Item class="ServerScriptService" referent="RBX_SSS">
		<Properties>
			<string name="Name">ServerScriptService</string>
		</Properties>
{script_item("Script", "GameServer", server_src, "RBX_SRV")}
	</Item>
	<Item class="StarterPlayer" referent="RBX_SP">
		<Properties>
			<string name="Name">StarterPlayer</string>
		</Properties>
		<Item class="StarterPlayerScripts" referent="RBX_SPS">
			<Properties>
				<string name="Name">StarterPlayerScripts</string>
			</Properties>
{script_item("LocalScript", "ClientMain", client_src, "RBX_CLI")}
		</Item>
	</Item>
	<Item class="Lighting" referent="RBX_LIGHT">
		<Properties>
			<string name="Name">Lighting</string>
			<float name="Brightness">2</float>
			<float name="AmbientR">0.35</float>
			<float name="AmbientG">0.35</float>
			<float name="AmbientB">0.4</float>
		</Properties>
	</Item>
	<Item class="SoundService" referent="RBX_SOUND">
		<Properties>
			<string name="Name">SoundService</string>
		</Properties>
	</Item>
</roblox>
'''

with open(OUT, "w", encoding="utf-8") as f:
    f.write(body)

print(f"OK: {OUT}")
