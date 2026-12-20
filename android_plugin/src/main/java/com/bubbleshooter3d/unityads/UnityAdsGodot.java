package com.bubbleshooter3d.unityads;

import android.app.Activity;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;

import androidx.annotation.NonNull;

import com.unity3d.ads.IUnityAdsInitializationListener;
import com.unity3d.ads.IUnityAdsLoadListener;
import com.unity3d.ads.IUnityAdsShowListener;
import com.unity3d.ads.UnityAds;
import com.unity3d.ads.UnityAdsShowOptions;
import com.unity3d.ads.metadata.MetaData;
import com.unity3d.services.banners.BannerErrorInfo;
import com.unity3d.services.banners.BannerView;
import com.unity3d.services.banners.UnityBannerSize;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

/**
 * Minimal Unity Ads bridge for Godot 4 (Android plugin v2).
 * GDScript: Engine.get_singleton("UnityAdsGodot")
 */
public class UnityAdsGodot extends GodotPlugin {

    public UnityAdsGodot(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "UnityAdsGodot";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("initialized"));
        signals.add(new SignalInfo("initialization_failed", String.class));
        signals.add(new SignalInfo("ad_loaded", String.class));
        signals.add(new SignalInfo("ad_load_failed", String.class, String.class));
        signals.add(new SignalInfo("ad_started", String.class));
        signals.add(new SignalInfo("ad_completed", String.class, Boolean.class));
        signals.add(new SignalInfo("ad_show_failed", String.class, String.class));
        signals.add(new SignalInfo("banner_loaded", String.class));
        signals.add(new SignalInfo("banner_failed", String.class, String.class));
        return signals;
    }

    private void emit(final String name, final Object... args) {
        runOnRenderThread(() -> emitSignal(name, args));
    }

    @UsedByGodot
    public void initialize(String gameId, boolean testMode) {
        Activity activity = getActivity();
        if (activity == null) {
            emit("initialization_failed", "No activity");
            return;
        }
        UnityAds.initialize(activity.getApplicationContext(), gameId, testMode, new IUnityAdsInitializationListener() {
            @Override
            public void onInitializationComplete() {
                emit("initialized");
            }

            @Override
            public void onInitializationFailed(UnityAds.UnityAdsInitializationError error, String message) {
                emit("initialization_failed", error + ": " + message);
            }
        });
    }

    @UsedByGodot
    public boolean isInitialized() {
        return UnityAds.isInitialized();
    }

    @UsedByGodot
    public void load(String placementId) {
        UnityAds.load(placementId, new IUnityAdsLoadListener() {
            @Override
            public void onUnityAdsAdLoaded(String placement) {
                emit("ad_loaded", placement);
            }

            @Override
            public void onUnityAdsFailedToLoad(String placement, UnityAds.UnityAdsLoadError error, String message) {
                emit("ad_load_failed", placement, error + ": " + message);
            }
        });
    }

    @UsedByGodot
    public void show(final String placementId) {
        final Activity activity = getActivity();
        if (activity == null) {
            emit("ad_show_failed", placementId, "No activity");
            return;
        }
        runOnUiThread(() -> UnityAds.show(activity, placementId, new UnityAdsShowOptions(), new IUnityAdsShowListener() {
            @Override
            public void onUnityAdsShowFailure(String placement, UnityAds.UnityAdsShowError error, String message) {
                emit("ad_show_failed", placement, error + ": " + message);
            }

            @Override
            public void onUnityAdsShowStart(String placement) {
                emit("ad_started", placement);
            }

            @Override
            public void onUnityAdsShowClick(String placement) {
            }

            @Override
            public void onUnityAdsShowComplete(String placement, UnityAds.UnityAdsShowCompletionState state) {
                emit("ad_completed", placement, state == UnityAds.UnityAdsShowCompletionState.COMPLETED);
            }
        }));
    }

    /** COPPA: true = treat this user as a child (no behavioural ads).
     *  Call before initialize() on every launch. */
    @UsedByGodot
    public void setNonBehavioral(boolean nonBehavioral) {
        Activity activity = getActivity();
        if (activity == null) return;
        MetaData data = new MetaData(activity.getApplicationContext());
        data.set("user.nonbehavioral", nonBehavioral);
        data.commit();
    }

    /** GDPR: true = player allowed personalised ads. */
    @UsedByGodot
    public void setGdprConsent(boolean consent) {
        Activity activity = getActivity();
        if (activity == null) return;
        MetaData data = new MetaData(activity);
        data.set("gdpr.consent", consent);
        data.commit();
    }

    /** CCPA / US privacy laws: true = player allowed data sale/sharing. */
    @UsedByGodot
    public void setPrivacyConsent(boolean consent) {
        Activity activity = getActivity();
        if (activity == null) return;
        MetaData data = new MetaData(activity);
        data.set("privacy.consent", consent);
        data.commit();
    }

    // ------------------------------------------------------------------
    //  Banner (320x50, bottom centre). Loaded once, then shown/hidden.
    // ------------------------------------------------------------------
    private BannerView banner;
    private boolean bannerWanted = false;

    @UsedByGodot
    public void loadBanner(final String placementId) {
        final Activity activity = getActivity();
        if (activity == null) return;
        runOnUiThread(() -> {
            if (banner != null) return;
            banner = new BannerView(activity, placementId, new UnityBannerSize(320, 50));
            banner.setListener(new BannerView.Listener() {
                @Override
                public void onBannerLoaded(BannerView view) {
                    emit("banner_loaded", placementId);
                }

                @Override
                public void onBannerFailedToLoad(BannerView view, BannerErrorInfo info) {
                    emit("banner_failed", placementId, info == null ? "unknown" : info.errorMessage);
                }
            });
            FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT,
                    Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
            activity.addContentView(banner, lp);
            banner.setVisibility(bannerWanted ? View.VISIBLE : View.GONE);
            banner.load();
        });
    }

    @UsedByGodot
    public void setBannerVisible(final boolean visible) {
        bannerWanted = visible;
        runOnUiThread(() -> {
            if (banner != null) banner.setVisibility(visible ? View.VISIBLE : View.GONE);
        });
    }

    @Override
    public void onMainDestroy() {
        if (banner != null) {
            banner.destroy();
            banner = null;
        }
        super.onMainDestroy();
    }
}
