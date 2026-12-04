{ upscaler }:

upscaler.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace upscaler/window.py \
      --replace-fail 'result = running_row.process.poll()' 'result = running_row.process.wait()'
  '';
})
