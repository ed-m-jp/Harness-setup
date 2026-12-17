# Request Mocking

Intercept, mock, modify, and block network requests.

## CLI Route Commands

```bash
# Mock with custom status
playwright-cli route "**/*.jpg" --status=404

# Mock with JSON body
playwright-cli route "**/api/users" --body='[{"id":1,"name":"Alice"}]' --content-type=application/json

# Add a header to the outgoing request
playwright-cli route "**/api/data" --header="X-Custom: value"

# Remove headers from requests
playwright-cli route "**/*" --remove-header=cookie,authorization

# List active routes
playwright-cli route-list

# Remove a route, or all routes
playwright-cli unroute "**/*.jpg"
playwright-cli unroute
```

## URL Patterns

```
**/api/users           - Exact path match
**/api/*/details       - Wildcard in path
**/*.{png,jpg,jpeg}    - Match file extensions
**/search?q=*          - Match query parameters
```

## Advanced Mocking with run-code

For conditional responses, request-body inspection, response modification, or delays:

```bash
# Conditional response based on a JSON request body
playwright-cli run-code "async page => {
  await page.route('**/api/login', async route => {
    const body = route.request().postDataJSON();
    if (body.username === 'admin') {
      await route.fulfill({ json: { token: 'mock-token' } });
    } else {
      await route.fulfill({ status: 401, json: { error: 'Invalid' } });
    }
  });
}"

# Modify a real response
playwright-cli run-code "async page => {
  await page.route('**/api/user', async route => {
    const response = await route.fetch();
    const json = await response.json();
    json.isPremium = true;
    await route.fulfill({ response, json });
  });
}"

# Abort / simulate offline (options: connectionrefused, timedout, connectionreset, internetdisconnected)
playwright-cli run-code "async page => {
  await page.route('**/api/offline', route => route.abort('internetdisconnected'));
}"

# Delayed response
playwright-cli run-code "async page => {
  await page.route('**/api/slow', async route => {
    await page.waitForTimeout(3000);
    await route.fulfill({ json: { data: 'loaded' } });
  });
}"
```
