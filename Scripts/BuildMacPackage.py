#!/usr/bin/env python3
"""Build a Mac app + DMG from this repository; no installed app or Codex files needed."""
from pathlib import Path
import argparse,os,plistlib,re,shutil,subprocess,tempfile,xml.etree.ElementTree as ET
parser=argparse.ArgumentParser();parser.add_argument('--output',type=Path);args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
version=re.search(r'#define MyAppVersion "([\d.]+)"',(root/'Setup/MailNotesAgent.iss').read_text(encoding='utf-8-sig')).group(1)
product=root/'Build/Products/OSXARM64';binary=product/'MailNotesAgent'
if not binary.is_file():raise SystemExit('Zuerst BuildAgent.cmd -Platform OSXARM64 auf Windows ausführen.')
output=args.output or root/'Build/Packages'/('MailNotesAgent-'+version+'-macOS-arm64.dmg')
if output.exists():raise SystemExit('Ausgabedatei existiert bereits: '+str(output))
def run(*command):subprocess.run(command,check=True)
with tempfile.TemporaryDirectory(prefix='mailnotes-package-') as scratch:
 work=Path(scratch);app=work/'MailNotesAgent.app';mac=app/'Contents/MacOS';resources=app/'Contents/Resources';mac.mkdir(parents=True);resources.mkdir()
 shutil.copy2(binary,mac/'MailNotesAgent');os.chmod(mac/'MailNotesAgent',0o755)
 for source in [root/'Resources/MacOS/Runtime/libcgsqlite3.dylib',root/'Resources/MacOS/OpenSSL/libssl.3.dylib',root/'Resources/MacOS/OpenSSL/libcrypto.3.dylib']:shutil.copy2(source,mac/source.name)
 # Delphi's Build target alone does not generate an Info.plist on a clean checkout.
 # Read the tracked project metadata instead of relying on an old deployed app.
 project=ET.parse(root/'Main/MailNotesAgent.dproj')
 metadata=next(e.text for e in project.iter() if e.tag.endswith('VerInfo_Keys') and (e.text or '').startswith('CFBundleName='))
 info={}
 for entry in metadata.split(';'):
  if '=' in entry:
   key,value=entry.split('=',1);value=value.replace('$(MSBuildProjectName)','MailNotesAgent')
   info[key]=True if value.lower() in ['true','yes'] else False if value.lower() in ['false','no'] else value
 info['CFBundleSupportedPlatforms']=['MacOSX'];info['LSMinimumSystemVersion']='11.0'
 info.update(CFBundleExecutable='MailNotesAgent',CFBundleIdentifier='de.mailnotes.agent',CFBundleName='MailNotesAgent',CFBundleDisplayName='MailNotes',CFBundlePackageType='APPL',CFBundleIconFile='MailNotesAgent.icns',CFBundleShortVersionString='.'.join(version.split('.')[:3]),CFBundleVersion='.'.join(version.split('.')[:3]),MailNotesProductVersion=version,CFBundleLocalizations=['de','en','nl'],LSUIElement=True,NSHighResolutionCapable=True,NSAppleEventsUsageDescription='MailNotes startet Outlook auf Ihren Wunsch neu, damit die neu gewählte Sprache auch im Taskpane verwendet wird.')
 plistlib.dump(info,(app/'Contents/Info.plist').open('wb'))
 packaged=work/output.name
 run('/bin/bash',str(root/'Resources/MacOS/BuildDmg.sh'),str(app),str(root/'Resources/AddIn'),str(packaged))
 run('/usr/bin/hdiutil','verify',str(packaged))
 output.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(packaged,output)
 print('PASS eigenständiges Mac-Paket: '+str(output))
