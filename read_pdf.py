import PyPDF2
import sys

pdf_path = r"C:\Users\durrani\.gemini\antigravity-ide\brain\d0c8dcda-5978-45ca-8442-e5598e57e9a6\.user_uploaded\media_1787654472365.pdf"

try:
    with open(pdf_path, 'rb') as file:
        reader = PyPDF2.PdfReader(file)
        text = ""
        for page in reader.pages:
            text += page.extract_text() + "\n"
        print(text)
except Exception as e:
    print(f"Error: {e}")
