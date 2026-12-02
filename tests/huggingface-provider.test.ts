import { HuggingFaceProvider } from '../src/core/providers/huggingface-provider';

describe('HuggingFaceProvider', () => {
    const originalFetch = globalThis.fetch;
    const mockFetch = jest.fn();
    beforeEach(() => { mockFetch.mockReset(); globalThis.fetch = mockFetch as unknown as typeof fetch; });
    afterEach(() => { globalThis.fetch = originalFetch; });

    it('uses the configured model and authenticated chat endpoint', async () => {
        mockFetch.mockResolvedValue({ ok: true, json: async () => ({ choices: [{ message: { content: 'Hello' } }] }) });
        const provider = new HuggingFaceProvider('test-token', 'org/model', () => true);
        const onToken = jest.fn(), onComplete = jest.fn();
        expect(await provider.generateText('Hi', 'Be concise', { onToken, onComplete })).toBe('Hello');
        const [url, options] = mockFetch.mock.calls[0];
        expect(url).toBe('https://router.huggingface.co/v1/chat/completions');
        expect(options.headers.Authorization).toBe('Bearer test-token');
        expect(JSON.parse(options.body)).toMatchObject({ model: 'org/model', messages: [{ role: 'system', content: 'Be concise' }, { role: 'user', content: 'Hi' }], stream: false });
        expect(options.redirect).toBe('error');
        expect(onToken).toHaveBeenCalledWith('Hello');
        expect(onComplete).toHaveBeenCalledWith('Hello');
        expect(provider.supportsToolCalling()).toBe(false);
    });

    it('does not send requests without consent, including after revocation', async () => {
        let consent = true;
        const provider = new HuggingFaceProvider('token', 'org/model', () => consent);
        consent = false;
        await expect(provider.generateText('private')).rejects.toThrow('privacy consent');
        expect(mockFetch).not.toHaveBeenCalled();
    });

    it.each([401, 403, 429, 503])('reports HTTP %i without exposing response data', async status => {
        mockFetch.mockResolvedValue({ ok: false, status });
        const onError = jest.fn();
        await expect(new HuggingFaceProvider('token', 'org/model', () => true).generateText('Hi', undefined, { onError })).rejects.toThrow('Hugging Face API error: ' + status);
        expect(onError).toHaveBeenCalledTimes(1);
    });

    it('rejects missing or empty completion', async () => {
        mockFetch.mockResolvedValue({ ok: true, json: async () => ({ choices: [] }) });
        await expect(new HuggingFaceProvider('token', 'org/model', () => true).generateText('Hi')).rejects.toThrow('no text');
    });

    it('sanitizes transport failures', async () => {
        mockFetch.mockRejectedValue(new Error('private-token'));
        await expect(new HuggingFaceProvider('token', 'org/model', () => true).generateText('Hi')).rejects.toThrow('request failed or timed out');
    });

    it('requires credentials and model', () => {
        expect(() => new HuggingFaceProvider('', 'org/model', () => true)).toThrow();
        expect(() => new HuggingFaceProvider('token', '', () => true)).toThrow();
    });
});
