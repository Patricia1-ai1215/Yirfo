typedef ReferenceMessageHandler = void Function(String message);

void Function() registerReferenceWebBridge(ReferenceMessageHandler onMessage) =>
    () {};
