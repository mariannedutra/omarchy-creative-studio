# Remotion — data templates

`studio/` (Remotion 4.0.548). Templates in `studio/src/templates/`, brand in `studio/src/theme.ts`.
Each template is registered in the `landscape`, `portrait`, `square` and `uhd` formats (`studio/src/Root.tsx`).

```bash
cd studio
npx remotion compositions                          # list
npx remotion render BarChart-portrait out.mp4 --props='{"title":"...","data":[{"label":"A","value":10}]}'
npm run dev                                        # Remotion Studio in the browser (local)
```

**License (checked 2026-12-06):** free for individuals and for organizations of up to 3 people, commercial use
included. Larger companies need a Company License (remotion.dev/docs/license). That is why the general motion
graphics templates live in HyperFrames (Apache-2.0).
