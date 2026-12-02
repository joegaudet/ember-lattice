// Every story, for the Jig page (jig/main.ts) and for the story tests (tests/stories-test.ts).
// It is outside app/, so the app does not load the stories.
import { presetStories } from '../app/stories/presets/presets.gts'

export const allStories: Record<string, unknown> = {
  ...import.meta.glob('../app/stories/**/*.story.gts', { eager: true }),
  ...presetStories,
}
