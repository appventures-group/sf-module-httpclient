# sf-module-httpclient

Salesforce Apex HTTP Client - Abstract base class for authenticated API calls with JSON parsing, multipart uploads, and error handling.

## Purpose

This module provides a production-proven abstract HTTP client for Salesforce Apex applications:

- **Authentication abstraction** - Override `setAuthentication()` for Bearer tokens, API keys, OAuth, etc.
- **URL templating** - Path parameters with `{param}` and `{+param}` (expanded form)
- **JSON handling** - Automatic serialization/deserialization with reserved keyword transformation
- **Multipart uploads** - File uploads with base64 encoding
- **Binary responses** - Download files as Blob
- **JSONL support** - Parse JSON Lines (streaming API responses)
- **Error handling** - HTTP status-specific exceptions with i18n Custom Labels
- **Logging** - Integrated request/response logging via Logger

## Dependencies

- **sf-module-logger** - Logging framework

## Installation

Add this module to your Salesforce project using git subtree:

```bash
# Add as subtree (first time)
git subtree add --prefix=src/yourproject/httpClient https://github.com/appventures-group/sf-module-httpclient.git main --squash

# Update from upstream
git subtree pull --prefix=src/yourproject/httpClient https://github.com/appventures-group/sf-module-httpclient.git main --squash
```

**Note:** Ensure sf-module-logger is installed first.

## Contents

- `classes/HttpClient.cls` - Abstract base class
- `classes/HttpClientException.cls` - Custom exception with error code and body
- `classes/HttpClientTest.cls` - Comprehensive test coverage
- `labels/CustomLabels.labels-meta.xml` - i18n error messages

## Usage

### Basic HTTP Client

```apex
public class MyApiClient extends HttpClient {

    private String apiKey;

    public MyApiClient(String apiKey) {
        this.apiKey = apiKey;
    }

    protected override void setAuthentication(HttpRequest request) {
        request.setHeader('Authorization', 'Bearer ' + apiKey);
    }

    protected override String getBaseUrl() {
        return 'https://api.example.com/v1';
    }

    // GET request with path parameter
    public MyResource getResource(String id) {
        return (MyResource) invoke(
            'GET',
            'resources/{id}',
            new Map<String, String>{ 'id' => id },
            null,  // no query params
            null,  // no body
            30000, // timeout ms
            MyResource.class
        );
    }

    // POST request with body
    public MyResource createResource(MyResource resource) {
        return (MyResource) invoke(
            'POST',
            'resources',
            null,     // no path params
            null,     // no query params
            resource, // request body (auto-serialized to JSON)
            30000,
            MyResource.class
        );
    }
}
```

### With Query Parameters

```apex
public List<MyResource> searchResources(String query, Integer limit) {
    Map<String, String> queryParams = new Map<String, String>{
        'q' => query,
        'limit' => String.valueOf(limit)
    };

    return (List<MyResource>) invoke(
        'GET',
        'resources/search',
        null,
        queryParams,
        null,
        30000,
        List<MyResource>.class
    );
}
```

### Custom Headers

```apex
public MyResource getWithHeaders(String id) {
    Map<String, String> customHeaders = new Map<String, String>{
        'X-Request-Id' => generateRequestId(),
        'Accept-Language' => 'en-US'
    };

    return (MyResource) invoke(
        'GET',
        'resources/{id}',
        new Map<String, String>{ 'id' => id },
        null,
        null,
        30000,
        MyResource.class,
        customHeaders
    );
}
```

### Multipart File Upload

```apex
public UploadResponse uploadFile(Blob fileData, String filename) {
    Map<String, Object> formFields = new Map<String, Object>{
        'file' => fileData,
        'filename' => filename,
        'description' => 'Uploaded via API'
    };

    return (UploadResponse) multipartInvoke(
        'POST',
        'files/upload',
        null,
        null,
        formFields,
        120000,
        UploadResponse.class
    );
}
```

### Binary Download

```apex
public Blob downloadFile(String fileId) {
    return invokeForBlob(
        'GET',
        'files/{id}/content',
        new Map<String, String>{ 'id' => fileId },
        null,
        null,
        60000
    );
}
```

### Custom Request Modification

```apex
protected override HttpRequest customizeRequest(HttpRequest request) {
    // Add custom headers for all requests
    request.setHeader('X-Client-Version', '1.0.0');
    return request;
}
```

### Custom Error Handling

```apex
protected override void handleErrorResponse(HttpResponse response) {
    Integer statusCode = response.getStatusCode();

    if (statusCode == 422) {
        // Handle validation errors specially
        throw new ValidationException(response.getBody());
    }

    // Fall back to default handling
    super.handleErrorResponse(response);
}
```

## API Reference

### Abstract Methods (must implement)

| Method | Description |
|--------|-------------|
| `setAuthentication(HttpRequest request)` | Set auth headers on request |
| `getBaseUrl()` | Return base URL for API |

### Virtual Methods (optional override)

| Method | Description |
|--------|-------------|
| `customizeRequest(HttpRequest request)` | Modify request before send |
| `parseJsonWithFiltering(String json, Type responseType)` | Custom JSON parsing |
| `handleErrorResponse(HttpResponse response)` | Custom error handling |

### Protected Methods

| Method | Description |
|--------|-------------|
| `invoke(...)` | Standard JSON HTTP call |
| `invoke(..., customHeaders)` | JSON HTTP call with custom headers |
| `multipartInvoke(...)` | Multipart/form-data HTTP call |
| `invokeForBlob(...)` | HTTP call returning binary Blob |
| `sanitizeRequestBody(String json)` | Transform reserved keywords |
| `buildFilteredJson(...)` | Build filtered JSON response |

## Features

### Reserved Keyword Handling

Apex reserved keywords (like `end`, `type`, `default`) are automatically transformed:
- **Outbound:** `end_x` in Apex becomes `end` in JSON
- **Inbound:** `end` in JSON becomes `end_x` in Apex

### Image Field Filtering

Large image fields are automatically filtered from responses to prevent heap issues.

### Custom Labels (i18n)

Error messages use Custom Labels for internationalization:
- `HTTP_AuthenticationFailed` - 401 errors
- `HTTP_AuthorizationFailed` - 403 errors
- `HTTP_ResourceNotFound` - 404 errors
- `HTTP_RateLimitExceeded` - 429 errors
- `HTTP_ServerError` - 5xx errors

## Security Considerations

### CRUD/FLS Responsibility

This HTTP client does not perform CRUD or FLS permission checks. Callers are responsible for:
- Ensuring the running user has appropriate permissions for any data passed to or received from the HTTP client
- Applying `Security.stripInaccessible()` to response data if it will be used in SOQL/DML operations
- Not logging or exposing sensitive data received from external APIs

### Path Parameter Security

Path parameters are validated to prevent directory traversal attacks. The following patterns are rejected:
- `..` (parent directory traversal)
- `//` (path manipulation)
- Values starting with `/` (absolute paths)

Any attempt to use these patterns will throw an `IllegalArgumentException`.

### Logging

Error responses are sanitized before logging to prevent information disclosure. Sensitive patterns (passwords, tokens, API keys) are redacted automatically.

### File Size Limits

Multipart uploads are limited to 4MB per file in synchronous contexts (6MB heap limit). After base64 encoding (~33% increase), a 4MB file uses approximately 5.3MB of heap space. For asynchronous contexts with 12MB heap, you can catch the `CalloutException` and implement custom handling for larger files.

### Governor Limits

The client tracks callout usage and logs warnings when approaching the 100 callout limit per transaction. When 80 or more callouts have been made, a warning is logged to help identify potential limit issues before they cause failures.

## Version

Current version: v1.0.0
