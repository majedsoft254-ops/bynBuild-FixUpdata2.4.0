from pathlib import Path
import xml.etree.ElementTree as ET

manifest = Path('android/app/src/main/AndroidManifest.xml')
ET.register_namespace('android', 'http://schemas.android.com/apk/res/android')
A = '{http://schemas.android.com/apk/res/android}'
tree = ET.parse(manifest)
root = tree.getroot()
app = root.find('application')
if app is None:
    raise SystemExit('Android application node not found')

def ensure_permission(name):
    if not any(x.tag == 'uses-permission' and x.get(A+'name') == name for x in root):
        ET.SubElement(root, 'uses-permission', {A+'name': name})

for permission in ['android.permission.RECEIVE_SMS', 'android.permission.SEND_SMS', 'android.permission.READ_CONTACTS', 'android.permission.WRITE_CONTACTS', 'android.permission.POST_NOTIFICATIONS']:
    ensure_permission(permission)

app.set(A+'label', 'الرد التلقائي ماجدبرهوت')
receiver = app.find("receiver[@android:name='com.raddad.raddad.SmsReceiver']", {'android': 'http://schemas.android.com/apk/res/android'})
if receiver is None:
    receiver = ET.SubElement(app, 'receiver', {A+'name': 'com.raddad.raddad.SmsReceiver', A+'enabled': 'true', A+'exported': 'true', A+'permission': 'android.permission.BROADCAST_SMS'})
ET.SubElement(receiver, 'intent-filter').append(ET.Element('action', {A+'name': 'android.provider.Telephony.SMS_RECEIVED'}))

service = app.find("service[@android:name='com.raddad.raddad.WhatsAppListener']", {'android': 'http://schemas.android.com/apk/res/android'})
if service is None:
    service = ET.SubElement(app, 'service', {A+'name': 'com.raddad.raddad.WhatsAppListener', A+'label': 'الرد التلقائي ماجدبرهوت - رد واتساب', A+'permission': 'android.permission.BIND_NOTIFICATION_LISTENER_SERVICE', A+'exported': 'true'})
ET.SubElement(service, 'intent-filter').append(ET.Element('action', {A+'name': 'android.service.notification.NotificationListenerService'}))
ET.indent(tree, space='    ')
tree.write(manifest, encoding='utf-8', xml_declaration=True)

# Keep the generated Android toolchain and only lower the app's minimum supported API.
gradle = Path('android/app/build.gradle.kts')
s = gradle.read_text()
s = s.replace('minSdk = flutter.minSdkVersion', 'minSdk = 23')
gradle.write_text(s)
