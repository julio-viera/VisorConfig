/// Keep automatic loads cheap. Larger buffers require an explicit user action.
const automaticFileBytes = 32 * 1024 * 1024;
const editableFileBytes = 256 * 1024 * 1024;

/// Limit the object graph independently of the size of individual strings.
int nodeLimit(int length) => length > 8 * 1024 * 1024 ? 1000000 : 100000;
