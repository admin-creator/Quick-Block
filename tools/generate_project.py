#!/usr/bin/env python3
"""Writes ios/Shieldly.xcodeproj. Re-run after adding or removing source files: python3 tools/generate_project.py"""
import hashlib
import re
from pathlib import Path

ios = Path(__file__).resolve().parent.parent / 'ios'
objects = {}

def uid(key):
    return hashlib.sha1(key.encode()).hexdigest()[:24].upper()

def add(key, isa, **fields):
    objects[uid(key)] = {'isa': isa, **fields}
    return uid(key)

def group(key, name, children, path=None, isa='PBXGroup'):
    fields = {'children': children, 'sourceTree': '<group>'}
    fields.update({'path': path} if path else {'name': name})
    return add('group:' + key, isa, **fields)

def ref(key, path, kind, name=None):
    fields = {'lastKnownFileType': kind, 'path': path, 'sourceTree': '<group>'}
    if name:
        fields['name'] = name
    return add('ref:' + key, 'PBXFileReference', **fields)

def build_file(key, file_ref, **extra):
    return add('build:' + key, 'PBXBuildFile', fileRef=file_ref, **extra)

def swift_group(folder, builds):
    refs = []
    for file in sorted((ios / folder).glob('*.swift')):
        r = ref(f'{folder}/{file.name}', file.name, 'sourcecode.swift')
        refs.append(r)
        builds.append(build_file(f'{folder}/{file.name}', r))
    return refs

# ---- files
xcconfig = ref('xcconfig', 'Shieldly.xcconfig', 'text.xcconfig')
config_group = group('Config', 'Config', [xcconfig], path='Config')

app_sources, app_resources = [], []
app_folders = [group(f, f, swift_group(f'Shieldly/{f}', app_sources), path=f) for f in ('App', 'Core', 'Features')]
res_children = [ref('app-info', 'Info.plist', 'text.plist.xml')]
for name, kind in (('Assets.xcassets', 'folder.assetcatalog'), ('PrivacyInfo.xcprivacy', 'text.xml')):
    r = ref(name, name, kind)
    res_children.append(r)
    app_resources.append(build_file(name, r))
strings = group('strings', 'Localizable.strings', [
    ref(f'strings-{lang}', f'{lang}.lproj/Localizable.strings', 'text.plist.strings', name=lang) for lang in ('en', 'hi')
], isa='PBXVariantGroup')
res_children.append(strings)
app_resources.append(build_file('strings', strings))
app_folders.append(group('Resources', 'Resources', res_children, path='Resources'))
app_group = group('Shieldly', 'Shieldly', app_folders, path='Shieldly')

ext_sources, ext_resources = [], []
ext_children = swift_group('ShieldlySafariExtension', ext_sources)
ext_children.append(ref('ext-info', 'Info.plist', 'text.plist.xml'))
web = []
for name, kind in (('manifest.json', 'text.json'), ('rules.json', 'text.json'), ('popup.html', 'text.html'),
                   ('popup.js', 'sourcecode.javascript'), ('popup.css', 'text.css'),
                   # folder references keep the directory structure inside the bundle
                   ('_locales', 'folder'), ('images', 'folder')):
    r = ref('web/' + name, name, kind)
    web.append(r)
    ext_resources.append(build_file('web/' + name, r))
ext_children.append(group('web', 'Resources', web, path='Resources'))
ext_group = group('ShieldlySafariExtension', 'ShieldlySafariExtension', ext_children, path='ShieldlySafariExtension')

test_sources = []
test_group = group('ShieldlyTests', 'ShieldlyTests', swift_group('ShieldlyTests', test_sources), path='ShieldlyTests')

def product(name, kind):
    return add('product:' + name, 'PBXFileReference', explicitFileType=kind, includeInIndex=0,
               path=name, sourceTree='BUILT_PRODUCTS_DIR')

app_product = product('Shieldly.app', 'wrapper.application')
ext_product = product('ShieldlySafariExtension.appex', 'wrapper.app-extension')
test_product = product('ShieldlyTests.xctest', 'wrapper.cfbundle')
products = group('Products', 'Products', [app_product, ext_product, test_product])
main_group = add('main', 'PBXGroup', children=[config_group, app_group, ext_group, test_group, products], sourceTree='<group>')

# ---- build settings
def config_list(owner, debug, release, base=None):
    ids = []
    for name, values in (('Debug', debug), ('Release', release)):
        fields = {'buildSettings': values, 'name': name}
        if base:
            fields['baseConfigurationReference'] = base
        ids.append(add(f'config:{owner}:{name}', 'XCBuildConfiguration', **fields))
    return add('configlist:' + owner, 'XCConfigurationList', buildConfigurations=ids,
               defaultConfigurationIsVisible=0, defaultConfigurationName='Release')

project_common = {
    'ALWAYS_SEARCH_USER_PATHS': 'NO', 'CLANG_ENABLE_MODULES': 'YES', 'CLANG_ENABLE_OBJC_ARC': 'YES',
    'IPHONEOS_DEPLOYMENT_TARGET': '17.0', 'SDKROOT': 'iphoneos', 'SWIFT_VERSION': '5.0',
    'ENABLE_USER_SCRIPT_SANDBOXING': 'YES',
}
project_configs = config_list('project',
    {**project_common, 'DEBUG_INFORMATION_FORMAT': 'dwarf', 'ENABLE_TESTABILITY': 'YES', 'ONLY_ACTIVE_ARCH': 'YES',
     'SWIFT_ACTIVE_COMPILATION_CONDITIONS': 'DEBUG', 'SWIFT_OPTIMIZATION_LEVEL': '-Onone'},
    {**project_common, 'DEBUG_INFORMATION_FORMAT': 'dwarf-with-dsym', 'SWIFT_COMPILATION_MODE': 'wholemodule',
     'VALIDATE_PRODUCT': 'YES'},
    base=xcconfig)

def target(name, product_ref, product_type, sources, resources, extra, settings, dependencies=()):
    values = {'CODE_SIGN_STYLE': 'Automatic', 'PRODUCT_NAME': '$(TARGET_NAME)', 'TARGETED_DEVICE_FAMILY': '1', **settings}
    phases = [
        add(f'{name}:sources', 'PBXSourcesBuildPhase', buildActionMask=2147483647, files=sources, runOnlyForDeploymentPostprocessing=0),
        add(f'{name}:frameworks', 'PBXFrameworksBuildPhase', buildActionMask=2147483647, files=[], runOnlyForDeploymentPostprocessing=0),
        add(f'{name}:resources', 'PBXResourcesBuildPhase', buildActionMask=2147483647, files=resources, runOnlyForDeploymentPostprocessing=0),
        *extra,
    ]
    return add('target:' + name, 'PBXNativeTarget', buildConfigurationList=config_list(name, values, values),
               buildPhases=phases, buildRules=[], dependencies=list(dependencies), name=name, productName=name,
               productReference=product_ref, productType=product_type)

def dependency(owner, name):
    proxy = add(f'proxy:{owner}:{name}', 'PBXContainerItemProxy', containerPortal=uid('project'), proxyType=1,
                remoteGlobalIDString=uid('target:' + name), remoteInfo=name)
    return add(f'dep:{owner}:{name}', 'PBXTargetDependency', target=uid('target:' + name), targetProxy=proxy)

ext_target = target('ShieldlySafariExtension', ext_product, 'com.apple.product-type.app-extension', ext_sources, ext_resources, [], {
    'PRODUCT_BUNDLE_IDENTIFIER': '$(SHIELDLY_BUNDLE_ID).SafariExtension',
    'INFOPLIST_FILE': 'ShieldlySafariExtension/Info.plist', 'GENERATE_INFOPLIST_FILE': 'NO', 'SKIP_INSTALL': 'YES',
    'LD_RUNPATH_SEARCH_PATHS': ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'],
})
embed = add('embed', 'PBXCopyFilesBuildPhase', buildActionMask=2147483647, dstPath='', dstSubfolderSpec=13,
            files=[build_file('embed', ext_product, settings={'ATTRIBUTES': ['RemoveHeadersOnCopy']})],
            name='Embed Foundation Extensions', runOnlyForDeploymentPostprocessing=0)
app_target = target('Shieldly', app_product, 'com.apple.product-type.application', app_sources, app_resources, [embed], {
    'PRODUCT_BUNDLE_IDENTIFIER': '$(SHIELDLY_BUNDLE_ID)', 'INFOPLIST_FILE': 'Shieldly/Resources/Info.plist',
    'GENERATE_INFOPLIST_FILE': 'NO', 'ASSETCATALOG_COMPILER_APPICON_NAME': 'AppIcon',
    'LD_RUNPATH_SEARCH_PATHS': ['$(inherited)', '@executable_path/Frameworks'],
}, [dependency('app', 'ShieldlySafariExtension')])
test_target = target('ShieldlyTests', test_product, 'com.apple.product-type.bundle.unit-test', test_sources, [], [], {
    'PRODUCT_BUNDLE_IDENTIFIER': '$(SHIELDLY_BUNDLE_ID).tests', 'GENERATE_INFOPLIST_FILE': 'YES',
    'TEST_HOST': '$(BUILT_PRODUCTS_DIR)/Shieldly.app/Shieldly', 'BUNDLE_LOADER': '$(TEST_HOST)',
}, [dependency('tests', 'Shieldly')])

add('project', 'PBXProject', attributes={'BuildIndependentTargetsInParallel': 1, 'LastSwiftUpdateCheck': 2620,
    'LastUpgradeCheck': 2620, 'TargetAttributes': {test_target: {'TestTargetID': app_target}}},
    buildConfigurationList=project_configs, compatibilityVersion='Xcode 14.0', developmentRegion='en',
    hasScannedForEncodings=0, knownRegions=['en', 'hi', 'Base'], mainGroup=main_group, productRefGroup=products,
    projectDirPath='', projectRoot='', targets=[app_target, ext_target, test_target])

def quote(text):
    text = str(text)
    if re.fullmatch(r'[A-Za-z0-9_./]+', text):
        return text
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"') + '"'

def dump(value, depth):
    tab = '\t' * depth
    if isinstance(value, dict):
        return '{\n' + ''.join(f'{tab}\t{quote(k)} = {dump(v, depth + 1)};\n' for k, v in value.items()) + tab + '}'
    if isinstance(value, list):
        return '(\n' + ''.join(f'{tab}\t{dump(v, depth + 1)},\n' for v in value) + tab + ')'
    return quote(value)

root = {'archiveVersion': 1, 'classes': {}, 'objectVersion': 56, 'objects': objects, 'rootObject': uid('project')}
project = ios / 'Shieldly.xcodeproj'
(project / 'xcshareddata/xcschemes').mkdir(parents=True, exist_ok=True)
# Group objects into per-type sections, as Xcode itself writes them.
sections = ''
for isa in sorted({o['isa'] for o in objects.values()}):
    body = ''.join(f'\t\t{k} = {dump(v, 2)};\n' for k, v in objects.items() if v['isa'] == isa)
    sections += f'\n/* Begin {isa} section */\n{body}/* End {isa} section */\n'
text = dump({**root, 'objects': {}}, 0).replace('objects = {\n\t};', 'objects = {' + sections + '\t};')
(project / 'project.pbxproj').write_text('// !$*UTF8*$!\n' + text + '\n')

def buildable(target_id, name, product_name):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_id}" '
            f'BuildableName="{product_name}" BlueprintName="{name}" ReferencedContainer="container:Shieldly.xcodeproj"/>')

app_ref = buildable(app_target, 'Shieldly', 'Shieldly.app')
(project / 'xcshareddata/xcschemes/Shieldly.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2620" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries>
      <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app_ref}</BuildActionEntry>
    </BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" shouldUseLaunchSchemeArgsEnv="YES">
    <Testables><TestableReference skipped="NO">{buildable(test_target, 'ShieldlyTests', 'ShieldlyTests.xctest')}</TestableReference></Testables>
  </TestAction>
  <LaunchAction buildConfiguration="Debug">
    <BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable>
  </LaunchAction>
  <ProfileAction buildConfiguration="Release"><BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
print('Wrote', project, f'({len(objects)} objects)')
