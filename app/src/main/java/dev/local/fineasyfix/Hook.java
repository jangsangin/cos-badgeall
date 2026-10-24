package dev.local.fineasyfix;

import java.lang.reflect.Method;

import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

/**
 * Fineasy(com.fintech.life)가 reflection으로 NfcAdapter.hasFeature(String)을 찾다가
 * NoSuchMethodException으로 실패하는 경우, 항상 true를 돌려주는 정적 스텁 Method를 대신 반환한다.
 * (static Method.invoke는 첫 인자(NfcAdapter 인스턴스)를 무시하므로 그대로 동작한다.)
 */
public class Hook implements IXposedHookLoadPackage {

    private static final String TARGET_PKG = "com.fintech.life";
    private static final String TAG = "FineasyFix: ";

    /** 앱이 호출하게 될 스텁. 어떤 feature 문자열을 묻는지 LSPosed 로그에 남긴다. */
    public static boolean hasFeatureStub(String feature) {
        XposedBridge.log(TAG + "hasFeature(" + feature + ") -> true");
        return true;
    }

    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) {
        if (!TARGET_PKG.equals(lpparam.packageName)) {
            return;
        }

        final Method stub;
        try {
            stub = Hook.class.getMethod("hasFeatureStub", String.class);
        } catch (Throwable t) {
            XposedBridge.log(TAG + "stub lookup failed: " + t);
            return;
        }

        XC_MethodHook hook = new XC_MethodHook() {
            @Override
            protected void afterHookedMethod(MethodHookParam param) {
                // 정상적으로 찾았다면 건드리지 않는다.
                if (param.getThrowable() == null) {
                    return;
                }
                if (!(param.thisObject instanceof Class)) {
                    return;
                }
                Class<?> owner = (Class<?>) param.thisObject;
                if (!"android.nfc.NfcAdapter".equals(owner.getName())) {
                    return;
                }
                if (param.args == null || param.args.length == 0
                        || !"hasFeature".equals(param.args[0])) {
                    return;
                }
                XposedBridge.log(TAG + "NfcAdapter.hasFeature not found, returning stub");
                param.setResult(stub); // setResult는 던져진 예외를 지운다.
            }
        };

        try {
            XposedBridge.hookAllMethods(Class.class, "getMethod", hook);
            XposedBridge.hookAllMethods(Class.class, "getDeclaredMethod", hook);
            XposedBridge.log(TAG + "hooks installed in " + lpparam.packageName);
        } catch (Throwable t) {
            XposedBridge.log(TAG + "hook install failed: " + t);
        }
    }
}
