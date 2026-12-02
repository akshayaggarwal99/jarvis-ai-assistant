import { LLMProvider, LLMResponse, StreamCallbacks, ToolDefinition } from '../llm-provider';

// Text-only provider; never interpret generated text as an executable tool call.
export class HuggingFaceProvider implements LLMProvider {
    readonly name = 'Hugging Face';
    constructor(private token: string, private model: string, private hasConsent: () => boolean) {
        if (!token.trim() || !model.trim()) throw new Error('Hugging Face token and model are required');
    }

    supportsToolCalling(): boolean { return false; }

    async generateText(prompt: string, systemPrompt?: string, callbacks?: StreamCallbacks): Promise<string> {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 30000);
        try {
            if (!this.hasConsent()) throw new Error('Cloud inference requires privacy consent');
            const messages = [
                ...(systemPrompt ? [{ role: 'system', content: systemPrompt }] : []),
                { role: 'user', content: prompt }
            ];
            const response = await fetch('https://router.huggingface.co/v1/chat/completions', {
                method: 'POST',
                redirect: 'error',
                signal: controller.signal,
                headers: { Authorization: 'Bearer ' + this.token, 'Content-Type': 'application/json' },
                body: JSON.stringify({ model: this.model, messages, max_tokens: 1024, stream: false })
            });
            if (!response.ok) throw new Error('Hugging Face API error: ' + response.status);
            const data = await response.json() as { choices?: { message?: { content?: unknown } }[] };
            const text = data.choices?.[0]?.message?.content;
            if (typeof text !== 'string' || !text.trim()) throw new Error('Hugging Face returned no text');
            callbacks?.onToken?.(text);
            callbacks?.onComplete?.(text);
            return text;
        } catch (error) {
            const safe = error instanceof Error && /^(Hugging Face API error: \d+|Hugging Face returned no text|Cloud inference requires privacy consent)$/.test(error.message)
                ? error : new Error('Hugging Face request failed or timed out');
            callbacks?.onError?.(safe);
            throw safe;
        } finally {
            clearTimeout(timer);
        }
    }

    async callWithTools(prompt: string, _tools: ToolDefinition[], systemPrompt?: string): Promise<LLMResponse> {
        return { type: 'text', text: await this.generateText(prompt, systemPrompt) };
    }
}
