#include "system_theme.h"

#include <gtk/gtk.h>

static constexpr char kPortalName[] = "org.freedesktop.portal.Desktop";
static constexpr char kPortalPath[] = "/org/freedesktop/portal/desktop";
static constexpr char kPortalSettings[] = "org.freedesktop.portal.Settings";
static constexpr char kAppearance[] = "org.freedesktop.appearance";
static constexpr char kColorScheme[] = "color-scheme";
static constexpr char kPreferDark[] = "gtk-application-prefer-dark-theme";

// What the portal answers; 0 also stands for no portal.
enum { kNoPreference = 0, kDark = 1, kLight = 2 };

static FlMethodChannel* channel = nullptr;
static guint32 color_scheme = kNoPreference;
static gboolean dark = FALSE;
// From the user's settings.ini.
static gboolean own_prefer_dark = FALSE;

// The value in its (possibly nested) variants.
static guint32 unpack_scheme(GVariant* value) {
  g_autoptr(GVariant) inner = g_variant_ref(value);
  while (g_variant_is_of_type(inner, G_VARIANT_TYPE_VARIANT)) {
    GVariant* next = g_variant_get_variant(inner);
    g_variant_unref(inner);
    inner = next;
  }
  return g_variant_is_of_type(inner, G_VARIANT_TYPE_UINT32)
             ? g_variant_get_uint32(inner)
             : static_cast<guint32>(kNoPreference);
}

// Whether the GTK theme writes light on dark. Its name doesn't tell: "Breeze-Dark", "Mint-Y-Dark-Aqua",
// "Adwaita" with prefer-dark in settings.ini, "Dracula".
static gboolean gtk_theme_is_dark() {
  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  GtkWidget* label = gtk_label_new(nullptr);
  gtk_container_add(GTK_CONTAINER(window), label);
  GdkRGBA text;
  gtk_style_context_get_color(gtk_widget_get_style_context(label),
                              GTK_STATE_FLAG_NORMAL, &text);
  gtk_widget_destroy(window);
  return 0.299 * text.red + 0.587 * text.green + 0.114 * text.blue > 0.5;
}

static void update() {
  GtkSettings* settings = gtk_settings_get_default();
  if (settings == nullptr) return;
  gboolean now;
  if (color_scheme == kNoPreference) {
    // Back to the user's own setting before looking at the theme.
    g_object_set(settings, kPreferDark, own_prefer_dark, nullptr);
    now = gtk_theme_is_dark();
  } else {
    now = color_scheme == kDark;
    g_object_set(settings, kPreferDark, now, nullptr);
  }
  if (now == dark) return;
  dark = now;
  g_autoptr(FlValue) value = fl_value_new_bool(dark);
  fl_method_channel_invoke_method(channel, "changed", value, nullptr, nullptr,
                                  nullptr);
}

static void portal_changed_cb(GDBusConnection* connection, const gchar* sender,
                              const gchar* path, const gchar* interface,
                              const gchar* signal, GVariant* parameters,
                              gpointer user_data) {
  if (!g_variant_is_of_type(parameters, G_VARIANT_TYPE("(ssv)"))) return;
  const gchar* ns;
  const gchar* key;
  g_autoptr(GVariant) value = nullptr;
  g_variant_get(parameters, "(&s&sv)", &ns, &key, &value);
  if (g_strcmp0(ns, kAppearance) != 0 || g_strcmp0(key, kColorScheme) != 0) {
    return;
  }
  color_scheme = unpack_scheme(value);
  update();
}

static void method_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                           gpointer user_data) {
  if (g_strcmp0(fl_method_call_get_name(call), "isDark") == 0) {
    g_autoptr(FlValue) value = fl_value_new_bool(dark);
    fl_method_call_respond_success(call, value, nullptr);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

void system_theme_start(FlBinaryMessenger* messenger) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  channel = fl_method_channel_new(messenger, "takto/system_theme",
                                  FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, method_call_cb, nullptr,
                                            nullptr);

  // The connection stays open as long as the app: the signal needs it.
  GDBusConnection* bus = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, nullptr);
  if (bus != nullptr) {
    g_dbus_connection_signal_subscribe(
        bus, kPortalName, kPortalSettings, "SettingChanged", kPortalPath,
        kAppearance, G_DBUS_SIGNAL_FLAGS_NONE, portal_changed_cb, nullptr,
        nullptr);
    // One second at most: the window waits for it.
    g_autoptr(GVariant) answer = g_dbus_connection_call_sync(
        bus, kPortalName, kPortalPath, kPortalSettings, "Read",
        g_variant_new("(ss)", kAppearance, kColorScheme),
        G_VARIANT_TYPE("(v)"), G_DBUS_CALL_FLAGS_NONE, 1000, nullptr, nullptr);
    if (answer != nullptr) {
      g_autoptr(GVariant) value = g_variant_get_child_value(answer, 0);
      color_scheme = unpack_scheme(value);
    }
  }
  GtkSettings* settings = gtk_settings_get_default();
  if (settings != nullptr) {
    g_object_get(settings, kPreferDark, &own_prefer_dark, nullptr);
    g_signal_connect(settings, "notify::gtk-theme-name", G_CALLBACK(update),
                     nullptr);
  }
  update();
}
