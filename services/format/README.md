# Formatting service

Build source edits from the shared lossless token store and render them in one
forward builder pass. The first rules trim trailing ASCII spaces/tabs and add a
final newline. Preserve indentation, line-ending spelling, literal bytes, comments,
and goal contents. Already canonical input returns its original string.

This is the initial formatting rule set, not a full Agda pretty-printer. It can
format lexically valid declarations beyond the currently checked subset without
treating them as checked code. Malformed lexical input is refused. Edit count
and output size are bounded; repeated substring replacement is not used.

Tests check idempotence, opaque token preservation, and continued checking of a
dependent identity. The safe significant-token model does not establish complete
Agda layout preservation or implementation refinement.
