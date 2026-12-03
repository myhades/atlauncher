import QtQuick 2.9
import WebOSServices 1.0

QtObject {
    id: client
    property string applicationId

    property Service transport: Service {
        id: service
        appId: client.applicationId
        property var pending: ({})
        function finish(token, result) {
            var cb = pending[token];
            if (!cb) return;
            delete pending[token];
            cb(result);
        }
        onResponse: {
            var r = null;
            try { r = JSON.parse(payload); } catch (e) {}
            finish(token, r);
        }
        onError: finish(token, { returnValue: false, errorCode: errorCode, errorText: errorText })
    }

    function call(uri, payload, done) {
        var m = /^(luna:\/\/[^\/]+)(\/.*)$/.exec(uri);
        if (!m) return;
        var token;
        try { token = service.call(m[1], m[2], JSON.stringify(payload || {})); }
        catch (e) {
            if (done) done({ returnValue: false, errorText: String(e) });
            return;
        }
        if (!token) {
            if (done) done({ returnValue: false, errorText: 'webOS service registration failed (token 0)' });
            return;
        }
        if (done) service.pending[token] = done;
    }
}
