"""Generate a disposable app fixture; never serve it on the production origin."""
from pathlib import Path
import re
import sys

source = Path(__file__).resolve().parents[2] / 'index.html'
output = Path(sys.argv[1])
html = re.sub(
    r'init\(\)\.then\(\(\) => applyHashRoute\(\)\)\.catch\(error => \{.*?\n\}\);',
    'runRuntimeTests();', source.read_text(), flags=re.S,
)
fixture = Path(__file__).with_name('fixture.js').read_text()
output.write_text(html.replace('<script>', '<script>' + fixture + '\n', 1))
