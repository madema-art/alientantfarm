function Receive-Package($id,$path) {
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $client = New-Object Net.Http.HttpClient($handler)
    try {
        $client.Timeout = [TimeSpan]::FromSeconds(90)
        $client.MaxResponseContentBufferSize = 268435456
        $client.DefaultRequestHeaders.UserAgent.ParseAdd('AlienAntFarm/1.0')
        $client.DefaultRequestHeaders.Accept.ParseAdd('application/octet-stream')
        if ($headers.ContainsKey("Authorization")) { $client.DefaultRequestHeaders.Add('Authorization',$headers.Authorization) }
        $url = "$api/releases/assets/$id"
        for ($i=0; $i -lt 4; $i++) {
            $task = $client.GetAsync($url)
            while (!$task.IsCompleted) {
                [Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 40
            }
            $reply = $task.GetAwaiter().GetResult()
            if ($reply.IsSuccessStatusCode) {
                [IO.File]::WriteAllBytes($path,$reply.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult())
                return
            }
            $client.DefaultRequestHeaders.Authorization = $null
            $url = $reply.Headers.Location
            if (!$url -or $url.Scheme -ne 'https') { throw 'Download failed' }
        }
        throw 'Too many redirects'
    } finally { $client.Dispose() }
}
