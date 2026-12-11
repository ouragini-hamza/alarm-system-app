from pathlib import Path
import xml.etree.ElementTree as ET

root = Path("android")
manifest = root / "app/src/main/AndroidManifest.xml"
if not manifest.exists():
    raise SystemExit("AndroidManifest.xml introuvable après flutter create.")

ET.register_namespace("android", "http://schemas.android.com/apk/res/android")
tree = ET.parse(manifest)
app = tree.getroot()
android = "{http://schemas.android.com/apk/res/android}"

permissions = [
    "android.permission.SEND_SMS",
    "android.permission.RECEIVE_SMS",
    "android.permission.READ_SMS",
    "android.permission.READ_PHONE_STATE",
]
existing = {node.get(android + "name") for node in app.findall("uses-permission")}
for permission in permissions:
    if permission not in existing:
        node = ET.Element("uses-permission")
        node.set(android + "name", permission)
        app.insert(0, node)

application = app.find("application")
if application is None:
    raise SystemExit("Balise application introuvable.")
receiver_exists = any(
    node.get(android + "name") == ".SmsReceiver"
    for node in application.findall("receiver")
)
if not receiver_exists:
    receiver = ET.SubElement(application, "receiver")
    receiver.set(android + "name", ".SmsReceiver")
    receiver.set(android + "exported", "true")
    receiver.set(android + "permission", "android.permission.BROADCAST_SMS")
    action_parent = ET.SubElement(receiver, "intent-filter")
    action = ET.SubElement(action_parent, "action")
    action.set(android + "name", "android.provider.Telephony.SMS_RECEIVED")

tree.write(manifest, encoding="utf-8", xml_declaration=True)

package_dir = root / "app/src/main/kotlin/com/ouragini/alarm_system_app"
package_dir.mkdir(parents=True, exist_ok=True)
(package_dir / "MainActivity.kt").write_text(
    Path("tool/android/MainActivity.kt").read_text(encoding="utf-8"), encoding="utf-8"
)
(package_dir / "SmsReceiver.kt").write_text(
    Path("tool/android/SmsReceiver.kt").read_text(encoding="utf-8"), encoding="utf-8"
)
print("Android configuré : permissions SMS, réception SMS et pont natif SIM/SMS.")
