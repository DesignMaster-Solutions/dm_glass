# dm_glass

Liquid Glass navigation for our Flutter apps (iOS, Android, web; zero dependencies).

- `GlassSurface`: blurred + saturated backdrop, specular rim, soft shadow.
- `GlassTabBar`: one bubble that flows between tabs on a spring, stretches on the way,
  lifts into a clear lens while dragged, and tints the icon under it.
- `GlassNavScaffold`: floating glass capsule at the bottom; on the iPhone Duo the tabs
  become a vertical rail inside the system status column on the right edge.

```yaml
dependencies:
  dm_glass:
    git:
      url: https://github.com/DesignMaster-Solutions/dm_glass.git
      ref: v0.1.0
```

Rule and rollout: `~/Dev/clauditor/docs/decisoes/liquid-glass.md`.
