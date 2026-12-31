# dm_glass

Liquid Glass navigation for our Flutter apps (iOS, Android, web; zero dependencies).

- `GlassSurface`: blurred + saturated backdrop, specular rim, soft shadow.
- `GlassTabBar`: one bubble that flows between tabs on a spring, stretches on the way,
  lifts into a clear lens while dragged, and tints the icon under it.
- `GlassScaffold`: a `Scaffold` whose app bar sits beside the clock on the iPhone Duo open and
  upright (iOS reserves only the right corner there). Same as `Scaffold` anywhere else.
- `GlassNavScaffold`: floating glass capsule at the bottom; on the iPhone Duo the tabs
  become a vertical rail inside the system status column on the right edge.

```yaml
dependencies:
  dm_glass:
    git:
      url: https://github.com/DesignMaster-Solutions/dm_glass.git
      ref: v0.3.0 # Flutter 3.47: v0.2.13-clock
```

Rule and rollout: `~/Dev/clauditor/docs/decisoes/liquid-glass.md`.
