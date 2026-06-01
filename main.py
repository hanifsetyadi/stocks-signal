from producer import fetch_and_stream
from info import getinfo
from consumer import consumer

def main():
    fetch_and_stream()
    getinfo()
    consumer()
        
if __name__ == "__main__":
    main()
