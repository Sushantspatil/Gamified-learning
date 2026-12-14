import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skillverse_app/app/theme/app_theme.dart';
import 'package:skillverse_app/core/providers/core_providers.dart';
import 'package:skillverse_app/core/storage/local_storage_service.dart';
import 'package:skillverse_app/features/wallet/data/models/wallet_balance_model.dart';
import 'package:skillverse_app/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:skillverse_app/features/character3d/presentation/character_3d_view.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import '../../test/mocks/wallet_mock_datasource.dart';

const dir=String.fromEnvironment('CAPTURE_DIR');
const width=int.fromEnvironment('WIDTH',defaultValue:414);
const path=String.fromEnvironment('SUBDIR',defaultValue:'raw');
const light=bool.fromEnvironment('LIGHT');
final key=GlobalKey();
final poses=<String,ui.Image>{};
Future<void> initCapture() async {
 TestWidgetsFlutterBinding.ensureInitialized();
 GoogleFonts.config.allowRuntimeFetching=false;
 WebViewPlatform.instance=_Renderer();
 Future<void> load(String family,String file) async{
   final loader= FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
   await loader.load();
 }
 await load('MaterialIcons','/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
 for(final w in [200,300,400,500,600,700,800]) {
    await load('PlusJakartaSans_${w==400?"regular":w}','$dir/fonts/$w.ttf');
 }
 for(final family in ['Roboto','Ahem','PlusJakartaSans','sans-serif']) {
    final loader=FontLoader(family);
    for(final w in [400,500,600,700,800]){loader.addFont(Future.value(ByteData.sublistView(File('$dir/fonts/$w.ttf').readAsBytesSync())));}
    await loader.load();
 }
 for(final file in Directory('$dir/poses/').listSync().whereType<File>()){
   if (!file.path.endsWith('.png'))continue;
   final codec=await ui.instantiateImageCodec(file.readAsBytesSync());
   poses[file.uri.pathSegments.last.split('.').first]=(await codec.getNextFrame()).image;
   codec.dispose();
 }
}
class _Renderer extends WebViewPlatform{
 @override PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params)=>_Controller(params);
 @override PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params)=>_Nav(params);
 @override PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams params)=>_Char(params);
}
class _Nav extends PlatformNavigationDelegate{
 _Nav(super.params):super.implementation();
 @override Future<void> setOnNavigationRequest(NavigationRequestCallback callback)async{}
 @override Future<void> setOnWebResourceError(WebResourceErrorCallback callback)async{}
}
class _Controller extends PlatformWebViewController {
 _Controller(super.params):super.implementation();
 JavaScriptChannelParams? channel;
 @override Future<void> setJavaScriptMode(JavaScriptMode mode)async{}
 @override Future<void> setBackgroundColor(Color c)async{}
 @override Future<void> addJavaScriptChannel(JavaScriptChannelParams c)async{channel=c;}
 @override Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate nav)async{}
 @override Future<void> runJavaScript(String js)async{}
 @override Future<void> loadFlutterAsset(String key)async{
  Future.microtask((){
   channel?.onMessageReceived(const JavaScriptMessage(message:'loaded'));
   channel?.onMessageReceived(const JavaScriptMessage(message:'ready'));
  });
 }
}
class _Char extends PlatformWebViewWidget{
 _Char(super.params):super.implementation();
 @override Widget build(BuildContext context) {
   final c=context.findAncestorWidgetOfExactType<Character3dView>();
   final pose=c?.framing==Character3dFraming.strip?'strip':c?.state==Character3dState.run?'run':c?.initialAction?.id??'idle';
   return RawImage(image:poses[pose]??poses['idle'],fit:BoxFit.contain,filterQuality:FilterQuality.high);
 }
}
Future<void> mount(WidgetTester tester,Widget home,{List<Override> overrides=const [],int frames=28,Map<String,Object> prefs=const {}})async{
 SharedPreferences.setMockInitialValues(prefs);
 final storage=await LocalStorageService.create();
 tester.view.physicalSize=const Size(1080,1920);
 tester.view.devicePixelRatio=1080.0/width;
 addTearDown(tester.view.reset);
 final app=home is MaterialApp?home:MaterialApp(debugShowCheckedModeBanner:false,theme:light?AppTheme.lightTheme:AppTheme.darkTheme,home:home);
 await tester.pumpWidget(ProviderScope(overrides:[localStorageServiceProvider.overrideWithValue(storage),walletDatasourceProvider.overrideWithValue(WalletMockDatasource(initialBalance:const WalletBalanceModel(coins:1240,gems:32))),...overrides],child:RepaintBoundary(key:key,child:app)));
 for(int i=0;i<frames;i++){await tester.pump(const Duration(milliseconds:50));}
}
Future<void> snap(WidgetTester tester,String name)async{
 await tester.pump();
 final boundary=tester.renderObject(find.byKey(key)) as RenderRepaintBoundary;
 await tester.runAsync(()async{
   final img=await boundary.toImage(pixelRatio:1080.0/width-0.0000001);
   final data=await img.toByteData(format:ui.ImageByteFormat.png);
   Directory('$dir/$path').createSync(recursive:true);
   File('$dir/$path/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
   print('CAPTURED $name ${img.width}x${img.height}');
   img.dispose();
 });
}
