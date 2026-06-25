from transformers import pipeline

print("Loading embedded TinyLlama 1.1B model...")
# Initialize the text-generation pipeline from our local directory
generator = pipeline('text-generation', model='/app/model')

# TinyLlama uses a specific prompt format
prompt = "<|system|>\nYou are a helpful AI assistant.</s>\n<|user|>\nWhy is Shadow AI a security risk?</s>\n<|assistant|>\n"

print("Generating response...")
result = generator(prompt, max_new_tokens=50)

print(f"Result:\n{result[0]['generated_text']}")
