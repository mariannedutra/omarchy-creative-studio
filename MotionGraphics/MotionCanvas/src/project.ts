import {makeProject} from '@motion-canvas/core';
import code from './scenes/code?scene';

// Resolution and fps live in src/project.meta (editable in the editor: Video Settings tab).
export default makeProject({
  scenes: [code],
});
