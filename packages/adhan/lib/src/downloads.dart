<?xml version="1.0" encoding="utf-8"?>
<!--
  The adhan sounds are never referenced from code by id: the notification
  plugin looks them up by name at run time
  (`RawResourceAndroidNotificationSound('adhan_full_28s')` becomes a
  `getIdentifier` call inside the plugin). The release build shrinks
  resources, so without this file the shrinker sees no reference and strips
  every mp3 out of the APK, and the alert then arrives silently.

  `tools:keep` is the shrinker's own directive, which is why this is a
  resource file and not a code reference: a reference in Kotlin is dead code
  and R8 removes it before the shrinker ever runs.

  Anything added to AdhanSound in packages/adhan/lib/src/preferences.dart has
  to be listed here too - both the cut the channel plays and the full
  recording the preview plays.
-->
<resources xmlns:tools="http://schemas.android.com/tools"
    tools:keep="@raw/adhan_chime,@raw/adhan_full_28s,@raw/adhan_full_preview,@raw/adhan_asim_28s,@raw/adhan_asim_preview,@raw/adhan_andrewler_28s,@raw/adhan_hassan2_28s,@raw/adhan_ali_mulla_28s,@raw/adhan_farouk_28s,@raw/adhan_rifat_28s,@raw/adhan_rifat_preview,@raw/adhan_haram_abdulmalik_28s,@raw/adhan_haram_ghazi_28s,@raw/adhan_haram_faisal_28s,@raw/adhan_nabawi_rajab_28s,@raw/adhan_nabawi_afifi_28s,@raw/adhan_aqsa_naji_28s,@raw/adhan_nafis_28s,@raw/adhan_daghreeri_28s,@raw/adhan_hamdani_28s,@raw/adhan_zamil_28s,@raw/adhan_ali_mulla_10s,@raw/adhan_andrewler_10s,@raw/adhan_aqsa_naji_10s,@raw/adhan_asim_10s,@raw/adhan_daghreeri_10s,@raw/adhan_farouk_10s,@raw/adhan_full_10s,@raw/adhan_hamdani_10s,@raw/adhan_haram_abdulmalik_10s,@raw/adhan_haram_faisal_10s,@raw/adhan_haram_ghazi_10s,@raw/adhan_hassan2_10s,@raw/adhan_nabawi_afifi_10s,@raw/adhan_nabawi_rajab_10s,@raw/adhan_nafis_10s,@raw/adhan_rifat_10s,@raw/adhan_zamil_10s" />
