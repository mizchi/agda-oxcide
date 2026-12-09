# Lossless lexer

Store token kinds, byte ranges, and source positions in growing parallel arrays.
Token access returns an unboxed product; spellings are copied only by the explicit
text accessor. Green leaves borrow the same source snapshot. Concrete tokens
partition every byte; EOF is a virtual zero-width token. Pragmas and holes stay
semantically visible, while comments and whitespace remain available to tools.

Scanning is iterative, including nested comments and holes. Source bytes, token
count, nesting, and retained diagnostic count have explicit limits. Suppressing
diagnostic text never suppresses the error state. Unicode scalar columns, CRLF,
tabs, and a leading BOM have explicit position handling. Malformed UTF-8 remains
recoverable in comments and literals as well as ordinary source.

The current lexer recognizes decimal digit runs and retains other literal syntax
without interpreting escapes, floats, or numeric separators. Literal validation,
mixfix parsing, and complete layout conformance belong to later surface passes;
lexical success alone is never checking success. The safe model describes exact
token reconstruction and bytewise recovery, not a refinement of array operations.
