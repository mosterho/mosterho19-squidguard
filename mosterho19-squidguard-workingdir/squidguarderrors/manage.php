<?php
// =========================================================================
// CONFIGURATION - Paths inside the php:8-apache container
// =========================================================================
$dbBaseDir      = '/var/lib/squidguard/db';
$blacklistsDir  = $dbBaseDir . '/blacklists';
$whitelistDir   = $dbBaseDir . '/whitelists';
$whitelistFile  = $whitelistDir . '/domains';
$templateFile   = '/var/www/squidGuard.conf.template';
$statusLog      = '/var/lib/squidguard/web-update.log';

$statusMessage  = '';
$statusType     = '';

// =========================================================================
// 1. SCAN UT1 CATEGORIES IN /var/lib/squidguard/db/blacklists
// =========================================================================
$categories = [];
if (is_dir($blacklistsDir)) {
    $items = scandir($blacklistsDir);
    foreach ($items as $item) {
        if ($item === '.' || $item === '..') continue;
        $catPath = $blacklistsDir . '/' . $item;
        if (!is_dir($catPath)) continue;

        // Check which valid list files exist and are non-empty
        $hasDomains = file_exists("$catPath/domains") && filesize("$catPath/domains") > 0;
        $hasUrls    = file_exists("$catPath/urls") && filesize("$catPath/urls") > 0;
        $hasExpr    = file_exists("$catPath/expressions") && filesize("$catPath/expressions") > 0;

        if (!$hasDomains && !$hasUrls && !$hasExpr) continue;

        $usageText = 'No description available.';
        if (file_exists("$catPath/usage")) {
            $usageText = trim(file_get_contents("$catPath/usage"));
        }

        $categories[$item] = [
            'name'        => $item,
            'domains'     => $hasDomains,
            'urls'        => $hasUrls,
            'expressions' => $hasExpr,
            'usage'       => $usageText,
            'compiled'    => ($hasDomains && file_exists("$catPath/domains.db")) || ($hasUrls && file_exists("$catPath/urls.db"))
        ];
    }
    ksort($categories);
}

// =========================================================================
// 2. LOAD EXISTING WHITELIST DOMAINS
// =========================================================================
$whitelistEntries = [];
if (file_exists($whitelistFile)) {
    $lines = file($whitelistFile, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
    if ($lines !== false) {
        foreach ($lines as $line) {
            $trimmed = trim($line);
            if ($trimmed !== '' && $trimmed[0] !== '#') {
                $whitelistEntries[] = $trimmed;
            }
        }
    }
}

// =========================================================================
// 3. DETECT CURRENTLY ACTIVE CATEGORIES FROM squidGuard.conf.template
// =========================================================================
$activeCategories = [];
if (file_exists($templateFile)) {
    $currentConf = file_get_contents($templateFile);
    if (preg_match_all('/!([a-zA-Z0-9_-]+)/', $currentConf, $matches)) {
        $activeCategories = array_unique($matches[1]);
    }
}

// =========================================================================
// 4. HANDLE FORM SUBMISSION (UPDATE WHITELIST & TEMPLATE)
// =========================================================================
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $errors = [];

    // A. Process Whitelist Input
    if (isset($_POST['whitelist_domains'])) {
        $rawLines = preg_split('/\r\n|\r|\n/', $_POST['whitelist_domains']);
        $cleanedDomains = [];

        foreach ($rawLines as $raw) {
            $domain = strtolower(trim($raw));
            if ($domain === '' || $domain[0] === '#') continue;

            // Strip http:// or https:// and any trailing URL path
            $domain = preg_replace('#^https?://#', '', $domain);
            $domain = explode('/', $domain)[0];
            $domain = rtrim($domain, '.');

            // Basic domain format validation
            if (preg_match('/^[a-z0-9.-]+\.[a-z]{2,}$/', $domain)) {
                $cleanedDomains[] = $domain;
            }
        }

        $cleanedDomains = array_unique($cleanedDomains);
        sort($cleanedDomains);
        $whitelistEntries = $cleanedDomains;

        if (!is_dir($whitelistDir)) {
            @mkdir($whitelistDir, 0775, true);
        }

        $whitelistContent = empty($cleanedDomains) ? "" : implode("\n", $cleanedDomains) . "\n";
        if (file_put_contents($whitelistFile, $whitelistContent) === false) {
            $errors[] = "Unable to write to $whitelistFile. Check host permissions for UID 33 (www-data).";
        }
    }

    // B. Process Selected Blacklist Categories
    $selected = isset($_POST['categories']) && is_array($_POST['categories']) ? $_POST['categories'] : [];
    $selected = array_intersect($selected, array_keys($categories));
    $activeCategories = $selected;

    // Only include dest whitelists if whitelists/domains exists and is non-empty
    $hasWhitelist = file_exists($whitelistFile) && filesize($whitelistFile) > 0;

    // Build squidGuard.conf.template matching your exact structure
    $conf  = "#\n";
    $conf .= "# CONFIG FILE FOR SQUIDGUARD\n";
    $conf .= "# Auto-generated by SquidGuard Web Manager on " . date('Y-m-d H:i:s') . "\n";
    $conf .= "# Caution: do NOT use comments inside { }\n";
    $conf .= "#\n\n";

    $conf .= "dbhome /var/lib/squidguard/db\n";
    $conf .= "logdir /var/log/squidguard\n\n";

    $conf .= "#\n# SOURCE ADDRESSES:\n#\n";
    $conf .= "src foo-clients {\n";
    $conf .= "\tip\t\t10.0.0.0/8  100.64.0.0/10  169.254.0.0/16  172.16.0.0/12  192.168.0.0/16\n";
    $conf .= "}\n\n";

    $conf .= "#\n# DESTINATION CLASSES:\n#\n";

    $passTokens = [];

    if ($hasWhitelist) {
        $conf .= "dest whitelists {\n";
        $conf .= "\tdomainlist\twhitelists/domains\n";
        $conf .= "}\n\n";
        $passTokens[] = "whitelists";
    }

    foreach ($selected as $catName) {
        $cat = $categories[$catName];
        $conf .= "dest $catName {\n";
        if ($cat['domains'])     $conf .= "\tdomainlist\tblacklists/$catName/domains\n";
        if ($cat['urls'])        $conf .= "\turllist\t\tblacklists/$catName/urls\n";
        if ($cat['expressions']) $conf .= "\texpressionlist\tblacklists/$catName/expressions\n";
        $conf .= "}\n\n";

        $passTokens[] = "!$catName";
    }

    $passTokens[] = "all";
    $passLine = implode(' ', $passTokens);

    $conf .= "#\n# ACL RULES:\n#\n";
    $conf .= "acl {\n";
    $conf .= "\tfoo-clients {\n";
    $conf .= "\t\tpass\t$passLine\n";
    $conf .= "\t\tredirect 302:http://\${WPAD_HOST}:\${WPAD_PORT}/index.html\n";
    $conf .= "\t}\n";
    $conf .= "\tdefault {\n";
    $conf .= "\t\tpass\tnone\n";
    $conf .= "\t}\n";
    $conf .= "}\n";

    if (file_put_contents($templateFile, $conf) === false) {
        $errors[] = "Unable to write to $templateFile. Check host permissions for UID 33 (www-data).";
    }

    if (empty($errors)) {
        @file_put_contents($statusLog, "Whitelist & template saved at " . date('Y-m-d H:i:s') . ". Waiting for host systemd watcher to compile and reload Squid...\n");
        $statusType = 'success';
        $statusMessage = 'Whitelist and template updated! The host watcher is compiling .db files and reloading Squid in the background.';
    } else {
        $statusType = 'danger';
        $statusMessage = implode(' ', $errors);
    }
}

$hasWhitelist = file_exists($whitelistFile) && filesize($whitelistFile) > 0;
$lastLogOutput = file_exists($statusLog) ? trim(file_get_contents($statusLog)) : '';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SquidGuard Category &amp; Whitelist Manager</title>
    <link rel="stylesheet" href="bootstrap/css/bootstrap.min.css">
</head>
<body class="bg-light">
<div class="container py-4">
    <div class="d-flex justify-content-between align-items-center mb-4">
        <h2>SquidGuard Filter Manager</h2>
        <div>
            <a href="manage.php" class="btn btn-outline-secondary btn-sm me-2">Refresh Status</a>
            <?php if ($hasWhitelist): ?>
                <span class="badge bg-success me-1"><?= count($whitelistEntries) ?> Whitelisted Domains</span>
            <?php else: ?>
                <span class="badge bg-secondary me-1">Whitelist Empty</span>
            <?php endif; ?>
            <span class="badge bg-primary"><?= count($activeCategories) ?> Blacklists Active</span>
        </div>
    </div>

    <?php if ($statusMessage): ?>
        <div class="alert alert-<?= $statusType ?>">
            <strong><?= htmlspecialchars($statusMessage) ?></strong>
        </div>
    <?php endif; ?>

    <?php if ($lastLogOutput): ?>
        <div class="card mb-4 border-secondary">
            <div class="card-header py-1 small fw-bold">Last Host Reload Log</div>
            <div class="card-body py-2 bg-dark text-light rounded-bottom">
                <pre class="mb-0 small"><?= htmlspecialchars($lastLogOutput) ?></pre>
            </div>
        </div>
    <?php endif; ?>

    <form method="POST">
        <!-- WHITELIST EDITOR CARD -->
        <div class="card shadow-sm mb-4 border-success">
            <div class="card-header bg-success text-white d-flex justify-content-between align-items-center">
                <span>Whitelisted Domains (Always Allowed)</span>
                <button type="submit" class="btn btn-light btn-sm fw-bold">Save &amp; Rebuild Databases</button>
            </div>
            <div class="card-body">
                <label for="whitelist_domains" class="form-label small text-muted">
                    Enter one domain per line (e.g., <code>example.com</code>). Subdomains are included automatically. Entries are deduplicated, sorted, and stripped of <code>http://</code> prefixes upon saving.
                </label>
                <textarea class="form-control font-monospace" id="whitelist_domains" name="whitelist_domains" rows="6" placeholder="example.com&#10;trustedsite.org"><?= htmlspecialchars(implode("\n", $whitelistEntries)) ?></textarea>
            </div>
        </div>

        <div class="card shadow-sm mb-4">
            <div class="card-header d-flex justify-content-between align-items-center">
                <span>Available Blacklist Categories (<?= count($categories) ?>)</span>
                <button type="submit" class="btn btn-primary">Save &amp; Rebuild Databases</button>
            </div>
            <div class="card-body">
                <div class="row row-cols-1 row-cols-md-2 row-cols-lg-3 g-3">
                    <?php foreach ($categories as $cat): 
                        $isChecked = in_array($cat['name'], $activeCategories);
                    ?>
                    <div class="col">
                        <div class="card h-100 <?= $isChecked ? 'border-primary' : '' ?>">
                            <div class="card-body">
                                <div class="form-check">
                                    <input class="form-check-input" type="checkbox" name="categories[]" 
                                           value="<?= htmlspecialchars($cat['name']) ?>" 
                                           id="cat_<?= htmlspecialchars($cat['name']) ?>"
                                           <?= $isChecked ? 'checked' : '' ?>>
                                    <label class="form-check-label fw-bold" for="cat_<?= htmlspecialchars($cat['name']) ?>">
                                        <?= htmlspecialchars($cat['name']) ?>
                                    </label>
                                </div>
                                <p class="card-text text-muted small mt-1 mb-2">
                                    <?= htmlspecialchars($cat['usage']) ?>
                                </p>
                                <div>
                                    <?php if ($cat['domains']): ?><span class="badge bg-info text-dark">domains</span><?php endif; ?>
                                    <?php if ($cat['urls']): ?><span class="badge bg-info text-dark">urls</span><?php endif; ?>
                                    <?php if ($cat['expressions']): ?><span class="badge bg-warning text-dark">expressions</span><?php endif; ?>
                                    <?php if ($cat['compiled']): ?>
                                        <span class="badge bg-success">.db ready</span>
                                    <?php else: ?>
                                        <span class="badge bg-secondary">uncompiled</span>
                                    <?php endif; ?>
                                </div>
                            </div>
                        </div>
                    </div>
                    <?php endforeach; ?>
                </div>
            </div>
            <div class="card-footer text-end">
                <button type="submit" class="btn btn-primary">Save &amp; Rebuild Databases</button>
            </div>
        </div>
    </form>
</div>
</body>
</html>
