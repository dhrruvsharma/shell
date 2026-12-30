// The focused window's border: a gradient across the window from the config's
// accent_primary to its accent_secondary (the wallpaper's colours, through
// colors.toml). It never reads `umbriel_time`, so nothing is redrawn for it.
vec4 border(vec2 uv) {
  // Umbriel's own ring, for its shape.
  float ring = umbriel_sample(uv).a;
  // From the bottom left corner of the window to the top right one.
  vec2 at = clamp((uv - umbriel_border_hole.xy) / umbriel_border_hole.zw, 0.0, 1.0);
  // The palette holds four colours over 0 to 1; the second is at a quarter.
  vec3 color = umbriel_palette_at(0.25 * (at.x + 1.0 - at.y) / 2.0).rgb;
  return vec4(color, 1.0) * ring;
}
